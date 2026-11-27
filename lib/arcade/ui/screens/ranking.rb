# frozen_string_literal: true

require_relative 'base'
require_relative '../../core/game'
require_relative '../../store/ranking'

module Arcade
  module UI
    module Screens
      # Ranking com uma aba por jogo (←→ troca de aba). Modo 2 jogadores não entra.
      class Ranking < Base
        def initialize(ctx, aba: 0)
          super(ctx)
          @jogos = Core::Registry.all
          @aba = aba.clamp(0, [@jogos.size - 1, 0].max)
        end

        attr_reader :aba

        def jogo = @jogos[@aba]

        def update(events)
          events.each do |e|
            case e.key
            when :left then @aba = (@aba - 1) % @jogos.size
            when :right, :tab then @aba = (@aba + 1) % @jogos.size
            when :esc, :enter then return pop
            end
          end
          invalidate! unless events.empty?
        end

        def draw(view)
          header(view, t(:ranking))
          return center(view, 6, t(:sem_jogos), :sutil) if @jogos.empty?

          desenhar_abas(view)
          entradas = ctx.banco.ranking(jogo.info[:id])
          if entradas.empty?
            center(view, 9, t(:ranking_vazio), :sutil)
          else
            tabela(view, entradas)
          end
          footer(view, [['←→', t(:ranking_trocar_aba)], ['Esc', t(:voltar)]])
        end

        private

        # Abas com rolagem: mostra uma janela de abas que cabe na tela e sempre inclui a ativa.
        def desenhar_abas(view)
          nomes = @jogos.map { |g| g.info[:nome] }
          inicio, fim = janela_de_abas(nomes, view.width - 8)
          view.write(1, 3, '‹', theme[:sutil]) if inicio.positive?
          largura = Widgets.tabs(view, 3, 3, nomes[inicio..fim], @aba - inicio, theme)
          view.write(3 + largura, 3, '›', theme[:sutil]) if fim < nomes.size - 1
          legenda = jogo.info[:tipo] == :aposta ? t(:ranking_legenda_aposta) : t(:ranking_legenda)
          view.write(3, 5, legenda, theme[:sutil])
        end

        def janela_de_abas(nomes, largura_max)
          largura = ->(a, b) { nomes[a..b].sum { |n| Text.width(n) + 3 } }
          inicio = 0
          inicio += 1 while largura.call(inicio, @aba) > largura_max
          fim = @aba
          fim += 1 while fim + 1 < nomes.size && largura.call(inicio, fim + 1) <= largura_max
          [inicio, fim]
        end

        def tabela(view, entradas)
          meu = ctx.perfil&.id
          linhas = entradas.each_with_index.map do |e, i|
            [medalha(i), e['nome'], e['pontos'], e['data'] || '—']
          end
          destaque = entradas.index { |e| e['perfil'] == meu }
          Widgets.table(view, 12, 7, [t(:col_posicao), t(:col_jogador), t(:col_pontos), t(:col_data)], linhas, theme,
                        widths: [5, 18, 10, 12], highlight: destaque)
        end

        def medalha(indice) = %w[🥇 🥈 🥉][indice] || "#{indice + 1}º"
      end
    end
  end
end
