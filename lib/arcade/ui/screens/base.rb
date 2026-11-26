# frozen_string_literal: true

require_relative '../../core/scene'
require_relative '../widgets'
require_relative '../layout'
require_relative '../text'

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

        def header(view, title)
          view.write(1, 0, 'ARCADE', theme[:titulo])
          view.write(8, 0, "· #{title}", theme[:sutil])
          perfil = ctx.perfil_atual
          if perfil
            right = "#{perfil.nome}  💎 #{perfil.gems}"
            view.write(view.width - Text.width(right) - 1, 0, right, theme[:gema])
          end
          view.write(0, 1, '─' * view.width, theme[:borda])
        end

        def footer(view, pairs)
          view.write(0, view.height - 2, '─' * view.width, theme[:borda])
          Widgets.hints(view, view.height - 1, pairs, theme)
        end

        def center(view, y, text, style = :texto)
          Widgets.centered(view, y, text, theme[style], width: view.width)
        end

        def any_key?(events) = !events.empty?
      end
    end
  end
end
