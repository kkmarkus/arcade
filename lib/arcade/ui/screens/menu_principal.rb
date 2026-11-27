# frozen_string_literal: true

require_relative 'base'
require_relative 'dialogs'
require_relative 'partida'
require_relative 'perfil'
require_relative 'ranking'
require_relative 'configuracoes'
require_relative '../../core/game'

module Arcade
  module UI
    module Screens
      # Menu principal: jogos registrados + opções do arcade.
      class MenuPrincipal < Base
        def initialize(ctx)
          super
          build_menu
        end

        def resumed
          super
          build_menu
        end

        def update(events)
          events.each do |e|
            action, value = @menu.handle(e)
            case action
            when :cancel then trocar_jogador
            when :select then escolher(value)
            end
            break if manager.current != self
          end
          invalidate! unless events.empty?
        end

        def draw(view)
          header(view, t(:menu_principal))
          perfil = ctx.perfil_atual
          view.write(3, 3, t(:ola, nome: perfil.nome), theme[:destaque])
          streak = perfil.streak
          view.write(3, 4, t(:streak_atual, n: streak, mult: Economy.multiplicador_streak(streak)), theme[:sutil])

          view.write(3, 6, t(:jogos), theme[:titulo])
          @menu.render(view, 2, 7, 34, theme)
          draw_descricao(view)
          footer(view, [['↑↓', t(:navegar)], ['Enter', t(:jogar)], ['Esc', t(:trocar_jogador)]])
        end

        private

        def build_menu
          index = @menu&.index || 0
          items = Core::Registry.all.map do |g|
            { label: g.info[:nome], value: [:jogo, g], hint: descricao(g) }
          end
          items << { label: t(:sem_jogos), value: [:nada], enabled: false } if items.empty?
          items << { label: '─' * 20, value: [:nada], enabled: false }
          items << { label: t(:perfil), value: [:perfil], hint: t(:perfil_dica) }
          items << { label: t(:ranking), value: [:ranking], hint: t(:ranking_dica) }
          items << { label: t(:configuracoes), value: [:configuracoes], hint: t(:configuracoes_dica) }
          items << { label: t(:trocar_jogador), value: [:trocar], hint: t(:trocar_jogador_dica) }
          items << { label: t(:sair), value: [:sair], hint: t(:sair_dica) }
          @menu = Menu.new(items, index: index)
        end

        # Descrição traduzida (chave descricao_<id>) ou a do próprio jogo.
        def descricao(game)
          key = :"descricao_#{game.info[:id]}"
          text = t(key)
          text == key.to_s ? game.info[:descricao] : text
        end

        def draw_descricao(view)
          item = @menu.selected
          return unless item&.hint

          Widgets.box(view, 40, 6, 38, 10, theme, title: item.label)
          Text.wrap(item.hint, 34).first(7).each_with_index do |line, i|
            view.write(42, 8 + i, line, theme[:texto])
          end
          kind, game = item.value
          return unless kind == :jogo

          stats = ctx.perfil_atual.stats(game.info[:id])
          view.write(42, 14, t(:recorde_partidas, melhor: stats['melhor'], partidas: stats['partidas']),
                     theme[:sutil])
        end

        def escolher(value)
          kind, game = value
          case kind
          when :jogo then push(Partida.preparar(ctx, game))
          when :perfil then push(Perfil.new(ctx))
          when :ranking then push(Ranking.new(ctx))
          when :configuracoes then push(Configuracoes.new(ctx))
          when :trocar then trocar_jogador
          when :sair then manager.clear
          end
        end

        def trocar_jogador = pop
      end
    end
  end
end
