# frozen_string_literal: true

require_relative 'text'

module Arcade
  module UI
    # Buffer de células. Desenha numa matriz e, no flush, escreve só as linhas
    # que mudaram desde o último frame, num único write. Sem flicker.
    #
    # Cada célula guarda [grafema, estilo]. Um emoji de largura 2 ocupa a célula
    # dele e marca a seguinte como CONT (continuação, não é impressa).
    class Canvas
      CONT = :cont
      BLANK = ' '

      attr_reader :width, :height

      def initialize(width, height)
        resize(width, height)
      end

      def resize(width, height)
        @width = width
        @height = height
        @chars = Array.new(height) { Array.new(width, BLANK) }
        @styles = Array.new(height) { Array.new(width, nil) }
        @previous = nil
      end

      # Força redesenho completo no próximo flush (ex.: após resize).
      def invalidate! = (@previous = nil)

      def clear
        @chars.each { |row| row.fill(BLANK) }
        @styles.each { |row| row.fill(nil) }
      end

      # Escreve texto a partir de (x, y). Retorna a coluna seguinte ao texto.
      def write(x, y, text, style = nil)
        return x if y.negative? || y >= @height

        col = x
        text.to_s.each_grapheme_cluster do |g|
          next if g == "\n"

          w = Text.grapheme_width(g)
          next if w.zero?
          break if col >= @width

          if col >= 0
            if col + w > @width
              put(col, y, BLANK, style)
            else
              put(col, y, g, style)
              put(col + 1, y, CONT, style) if w == 2
            end
          end
          col += w
        end
        col
      end

      def fill(x, y, w, h, char = BLANK, style = nil)
        h.times { |dy| write(x, y + dy, char * w, style) }
      end

      def char_at(x, y) = @chars.dig(y, x)
      def style_at(x, y) = @styles.dig(y, x)

      # Visão retangular com coordenadas relativas e recorte.
      def view(x, y, w, h) = View.new(self, x, y, w, h)

      # Linhas sem estilos (útil para testes e capturas).
      def plain_lines
        @chars.map { |row| row.reject { |c| c == CONT }.join }
      end

      def line_with_styles(y)
        out = +''
        current = nil
        @chars[y].each_with_index do |char, x|
          next if char == CONT

          style = @styles[y][x]
          if style != current
            out << "\e[0m" << style.to_s
            current = style
          end
          out << char
        end
        out << "\e[0m"
      end

      # Gera os bytes do frame (só linhas alteradas) e escreve uma única vez.
      def flush(io)
        frame = diff_frame
        return 0 if frame.empty?

        io.write(frame)
        io.flush if io.respond_to?(:flush)
        frame.bytesize
      end

      def diff_frame
        lines = Array.new(@height) { |y| line_with_styles(y) }
        out = +''
        out << "\e[0m\e[2J" if @previous.nil?
        lines.each_with_index do |line, y|
          next if @previous && @previous[y] == line

          out << "\e[#{y + 1};1H" << line
        end
        @previous = lines
        out
      end

      private

      def put(x, y, char, style)
        # Se sobrescrevemos metade de um emoji, apaga a outra metade.
        if char != CONT
          @chars[y][x - 1] = BLANK if @chars[y][x] == CONT && x.positive?
          @chars[y][x + 1] = BLANK if x + 1 < @width && @chars[y][x + 1] == CONT
        end
        @chars[y][x] = char
        @styles[y][x] = style
      end
    end

    # Recorte do canvas com origem própria.
    class View
      attr_reader :width, :height, :x, :y

      def initialize(canvas, x, y, width, height)
        @canvas = canvas
        @x = x
        @y = y
        @width = width
        @height = height
      end

      def write(cx, cy, text, style = nil)
        return cx if cy.negative? || cy >= @height || cx >= @width

        clipped = clip(cx, text)
        start = [cx, 0].max
        @canvas.write(@x + start, @y + cy, clipped, style)
        cx + Text.width(text)
      end

      def fill(cx, cy, w, h, char = Canvas::BLANK, style = nil)
        h.times { |dy| write(cx, cy + dy, char * w, style) }
      end

      def view(cx, cy, w, h) = View.new(@canvas, @x + cx, @y + cy, [w, @width - cx].min, [h, @height - cy].min)

      private

      def clip(cx, text)
        out = +''
        col = cx
        text.to_s.each_grapheme_cluster do |g|
          w = Text.grapheme_width(g)
          break if col + w > @width

          out << g if col >= 0
          col += w
        end
        out
      end
    end
  end
end
