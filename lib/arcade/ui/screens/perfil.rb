# frozen_string_literal: true

require_relative 'base'
require_relative '../../core/game'
require_relative '../../economy'

module Arcade
  module UI
    module Screens
      # Perfil do jogador: saldo, streak e estatísticas de cada jogo.
      class Perfil < Base
        def update(events)
          pop if events.any? { |e| %i[esc enter].include?(e.key) }
        end

        def draw(view)
          header(view, t(:perfil))
          perfil = ctx.perfil_atual
          view.write(3, 3, perfil.nome, theme[:titulo])
          view.write(3, 4, t(:perfil_resumo, gems: perfil.gems, streak: perfil.streak,
                                             mult: Economy.multiplicador_streak(perfil.streak)), theme[:texto])
          view.write(3, 5, t(:perfil_desde, data: perfil.raw['criado_em'] || '—',
                                            hoje: perfil.ganho_habilidade_em(ctx.banco.hoje),
                                            limite: Economy::LIMITE_DIARIO_HABILIDADE), theme[:sutil])
          tabela(view, perfil)
          footer(view, [['Esc/Enter', t(:voltar)]])
        end

        private

        def tabela(view, perfil)
          cabecalho = [t(:col_jogo), t(:col_partidas), t(:col_vitorias), t(:col_recorde), t(:col_gems)]
          linhas = Core::Registry.all.map do |g|
            s = perfil.stats(g.info[:id])
            [g.info[:nome], s['partidas'], s['vitorias'], s['melhor'], format('%+d', s['gems'])]
          end
          Widgets.table(view, 3, 7, cabecalho, linhas, theme, widths: [16, 9, 9, 9, 9])
          total = Core::Registry.all.sum { |g| perfil.stats(g.info[:id])['partidas'] }
          view.write(3, 9 + linhas.size, t(:perfil_total, partidas: total), theme[:sutil])
        end
      end
    end
  end
end
