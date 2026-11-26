# frozen_string_literal: true

require_relative 'text'

module Arcade
  module UI
    # Centralização de conteúdo e aviso de terminal pequeno.
    module Layout
      MIN_W = 80
      MIN_H = 24

      module_function

      # Área centralizada de w×h dentro do canvas.
      def frame(canvas, w = MIN_W, h = MIN_H)
        w = [w, canvas.width].min
        h = [h, canvas.height].min
        canvas.view((canvas.width - w) / 2, (canvas.height - h) / 2, w, h)
      end

      def too_small?(canvas, min_w = MIN_W, min_h = MIN_H)
        canvas.width < min_w || canvas.height < min_h
      end

      def draw_too_small(canvas, theme, i18n, min_w = MIN_W, min_h = MIN_H)
        lines = [
          i18n.t(:terminal_pequeno),
          i18n.t(:terminal_tamanho, w: canvas.width, h: canvas.height, min_w: min_w, min_h: min_h),
          i18n.t(:terminal_aumente)
        ]
        top = [(canvas.height - lines.size) / 2, 0].max
        lines.each_with_index do |line, i|
          text = Text.truncate(line, canvas.width)
          canvas.write([(canvas.width - Text.width(text)) / 2, 0].max, top + i, text,
                       i.zero? ? theme[:aviso] : theme[:texto])
        end
      end
    end
  end
end
