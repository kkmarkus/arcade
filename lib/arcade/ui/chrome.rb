# frozen_string_literal: true

require_relative 'widgets'
require_relative 'text'

module Arcade
  module UI
    # Cabeçalho e rodapé padrão, usados pelas telas e pelos jogos.
    module Chrome
      module_function

      def header(view, ctx, title)
        theme = ctx.theme
        view.write(1, 0, 'ARCADE', theme[:titulo])
        view.write(8, 0, "· #{title}", theme[:sutil])
        perfil = ctx.perfil_atual
        if perfil
          right = "#{perfil.nome}  💎 #{perfil.gems}"
          view.write(view.width - Text.width(right) - 1, 0, right, theme[:gema])
        end
        view.write(0, 1, '─' * view.width, theme[:borda])
      end

      def footer(view, ctx, pairs)
        view.write(0, view.height - 2, '─' * view.width, ctx.theme[:borda])
        Widgets.hints(view, view.height - 1, pairs, ctx.theme)
      end
    end
  end
end
