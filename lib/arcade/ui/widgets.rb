# frozen_string_literal: true

require_relative 'text'

module Arcade
  module UI
    module Widgets
      module_function

      BORDER = { tl: '╭', tr: '╮', bl: '╰', br: '╯', h: '─', v: '│' }.freeze

      # Caixa com borda arredondada e título opcional.
      def box(c, x, y, w, h, theme, title: nil, style: :borda, title_style: :titulo)
        b = BORDER
        c.write(x, y, b[:tl] + (b[:h] * (w - 2)) + b[:tr], theme[style])
        (1...(h - 1)).each do |dy|
          c.write(x, y + dy, b[:v], theme[style])
          c.write(x + w - 1, y + dy, b[:v], theme[style])
        end
        c.write(x, y + h - 1, b[:bl] + (b[:h] * (w - 2)) + b[:br], theme[style])
        return unless title

        label = " #{Text.truncate(title, w - 6)} "
        c.write(x + 2, y, label, theme[title_style])
      end

      # Texto centralizado horizontalmente dentro de `width` colunas.
      def centered(c, y, text, style, width: c.width, x: 0)
        col = x + ((width - Text.width(text)) / 2)
        c.write(col, y, text, style)
      end

      # Tabela simples: headers + linhas, larguras calculadas se não informadas.
      def table(c, x, y, headers, rows, theme, widths: nil, highlight: nil)
        widths ||= headers.each_index.map do |i|
          ([headers[i]] + rows.map { |r| r[i].to_s }).map { |s| Text.width(s) }.max
        end
        numerica = ->(i) { rows.first && rows.first[i].is_a?(Numeric) }
        line = headers.each_with_index.map do |h, i|
          numerica.call(i) ? Text.rjust(h, widths[i]) : Text.ljust(h, widths[i])
        end.join('  ')
        c.write(x, y, line, theme[:titulo])
        c.write(x, y + 1, '─' * Text.width(line), theme[:borda])
        rows.each_with_index do |row, r|
          cells = row.each_with_index.map do |cell, i|
            s = Text.truncate(cell.to_s, widths[i])
            cell.is_a?(Numeric) ? Text.rjust(s, widths[i]) : Text.ljust(s, widths[i])
          end
          style = highlight == r ? theme[:destaque] : theme[:texto]
          c.write(x, y + 2 + r, cells.join('  '), style)
        end
        widths
      end

      # Abas horizontais; devolve a largura total desenhada.
      def tabs(c, x, y, labels, active, theme)
        col = x
        labels.each_with_index do |label, i|
          text = " #{label} "
          c.write(col, y, text, i == active ? theme[:selecionado] : theme[:sutil])
          col += Text.width(text) + 1
        end
        col - x
      end

      # Linha de dicas de teclas, ex.: [['↑↓', 'navegar'], ['Enter', 'escolher']]
      def hints(c, y, pairs, theme, x: nil, width: c.width)
        parts = pairs.map { |k, v| [k, " #{v}"] }
        total = parts.sum { |k, v| Text.width(k) + Text.width(v) + 3 } - 3
        col = x || ((width - total) / 2)
        parts.each do |k, v|
          col = c.write(col, y, k, theme[:tecla])
          col = c.write(col, y, v, theme[:sutil])
          col += 3
        end
      end
    end

    # Menu vertical navegável por setas + Enter.
    class Menu
      Item = Data.define(:label, :value, :hint, :enabled) do
        def initialize(label:, value:, hint: nil, enabled: true) = super
      end

      attr_reader :items, :index

      def initialize(items, index: 0)
        @items = items.map { |i| i.is_a?(Item) ? i : Item.new(**i) }
        @index = index.clamp(0, [@items.size - 1, 0].max)
        @index = next_enabled(@index, 1) unless @items.empty? || @items[@index].enabled
      end

      def selected = @items[@index]

      # Retorna [:select, value], [:cancel] ou nil.
      def handle(event)
        case event.key
        when :up then move(-1)
        when :down, :tab then move(1)
        when :home then @index = next_enabled(0, 1)
        when :end then @index = next_enabled(@items.size - 1, -1)
        when :enter then return selected&.enabled ? [:select, selected.value] : nil
        when :esc then return [:cancel]
        end
        nil
      end

      def render(c, x, y, width, theme, gap: 0)
        @items.each_with_index do |item, i|
          row = y + (i * (gap + 1))
          label = Text.truncate(item.label, width - 4)
          if i == @index
            c.write(x, row, Text.ljust(" ▸ #{label}", width), theme[:selecionado])
          else
            c.write(x, row, "   #{label}", item.enabled ? theme[:texto] : theme[:sutil])
          end
        end
      end

      def height(gap: 0) = @items.empty? ? 0 : (@items.size * (gap + 1)) - gap

      private

      def move(delta)
        return if @items.empty?

        @index = next_enabled((@index + delta) % @items.size, delta)
      end

      def next_enabled(start, delta)
        @items.size.times do |n|
          i = (start + (n * delta)) % @items.size
          return i if @items[i].enabled
        end
        start
      end
    end

    # Campo de texto de uma linha.
    class TextField
      attr_reader :value

      def initialize(max: 16, filter: /[[:print:]]/, mask: nil, value: '')
        @max = max
        @filter = filter
        @mask = mask
        @value = +value
      end

      # Retorna :submit, :cancel ou nil.
      def handle(event)
        case event.key
        when :enter then return :submit
        when :esc then return :cancel
        when :backspace then @value = @value[0...-1]
        when :char
          @value << event.char if @value.length < @max && event.char.match?(@filter)
        end
        nil
      end

      def clear = (@value = +'')
      def display = @mask ? @mask * @value.length : @value

      def render(c, x, y, width, theme)
        text = Text.ljust("#{display}▏", width)
        c.write(x, y, text, theme[:destaque])
      end
    end
  end
end
