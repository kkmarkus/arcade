# frozen_string_literal: true

require_relative '../../core/scene'
require_relative '../widgets'
require_relative '../layout'
require_relative '../text'
require_relative '../chrome'

module Arcade
  module UI
    module Screens
      # Cena de tela padrão: área 80×24 centralizada, cabeçalho e rodapé.
      class Base < Core::Scene
        W = Layout::MIN_W
        H = Layout::MIN_H

        def render(canvas)
          view = Layout.frame(canvas, W, H)
          draw(view)
        end

        def draw(_view) = nil

        def header(view, title) = Chrome.header(view, ctx, title)
        def footer(view, pairs) = Chrome.footer(view, ctx, pairs)

        def center(view, y, text, style = :texto)
          Widgets.centered(view, y, text, theme[style], width: view.width)
        end

        def any_key?(events) = !events.empty?
      end
    end
  end
end
