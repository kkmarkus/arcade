# frozen_string_literal: true

require_relative '../../core/game'
require_relative '../../ui/layout'
require_relative '../../ui/chrome'
require_relative '../../ui/widgets'
require_relative '../../economy'
require_relative 'regras'

module Arcade
  module Games
    module ParPerfeito
      # Tela do Par Perfeito. Ranking pela maior pontuação.
      class Jogo < Core::Game
        info id: :par_perfeito, nome: 'Par Perfeito', tipo: :habilidade, ordem: 8,
             descricao: 'Deslize as peças com as setas: duas peças iguais viram uma só, com o dobro do valor. ' \
                        'Chegue à peça 2048 e faça o maior placar. Sair no meio guarda a pontuação.'

        TECLAS = { 'w' => :up, 's' => :down, 'a' => :left, 'd' => :right }.freeze
        CASA_L = 8
        CASA_A = 3
        # Estilo por faixa de valor (cores sobem com o número).
        FAIXAS = [[2, :texto], [8, :destaque], [32, :ok], [128, :aviso], [512, :gema], [2048, :erro]].freeze

        attr_reader :regras

        def initialize(ctx:, rng: Random.new, modo: :solo, tabuleiro: nil, **)
          super(ctx: ctx, rng: rng, modo: modo)
          @regras = Regras.new(rng: rng, tabuleiro: tabuleiro)
          @concluido = false
        end

        def update(events)
          return @concluido = true if @regras.encerrado? && !events.empty?

          events.each do |e|
            dir = e.char? ? TECLAS[e.char.downcase] : e.key
            next unless %i[up down left right].include?(dir)

            ctx.bell if @regras.mover(dir) && @regras.encerrado?
          end
          invalidate! unless events.empty?
        end

        def finished? = @concluido

        def result
          premio = Economy.premio_par_perfeito(@regras.pontuacao, @regras.maior_peca)
          { gems: premio[:gems], pontos: premio[:pontos],
            stats: { vitoria: premio[:vitoria], extras: { 'maior_peca' => @regras.maior_peca } } }
        end

        # Sair no meio guarda o placar atual (o jogo não tem como "perder" a pontuação já feita).
        def aviso_saida = t(:par_perfeito_sair, pontos: @regras.pontuacao)
        def resultado_saida = result

        def render(canvas)
          view = UI::Layout.frame(canvas, 80, 24)
          UI::Chrome.header(view, ctx, t(:par_perfeito_titulo, pontos: @regras.pontuacao))
          x0 = 8
          y0 = 3
          UI::Widgets.box(view, x0 - 1, y0 - 1, (Regras::LADO * CASA_L) + 2, (Regras::LADO * CASA_A) + 2, theme)
          @regras.tabuleiro.each_with_index do |linha, y|
            linha.each_with_index { |valor, x| desenhar_peca(view, x0 + (x * CASA_L), y0 + (y * CASA_A), valor) }
          end
          painel(view, 46, 4)
          UI::Chrome.footer(view, ctx, [['←↑↓→/WASD', t(:mover)], ['Esc', t(:sair)]])
        end

        private

        def estilo_para(valor)
          FAIXAS.reverse.find { |limite, _| valor >= limite }&.last || :sutil
        end

        def desenhar_peca(view, x, y, valor)
          if valor.zero?
            view.write(x + 1, y + 1, UI::Text.center('·', CASA_L - 2), theme[:sutil])
            return
          end
          estilo = theme[estilo_para(valor)]
          view.write(x + 1, y, '╭────╮', estilo)
          view.write(x + 1, y + 1, "│#{UI::Text.center(valor.to_s, 4)}│", estilo)
          view.write(x + 1, y + 2, '╰────╯', estilo)
        end

        def painel(view, x, y)
          view.write(x, y, t(:par_perfeito_pontos, pontos: @regras.pontuacao), theme[:titulo])
          view.write(x, y + 1, t(:par_perfeito_maior, peca: @regras.maior_peca), theme[:texto])
          recorde = ctx.perfil_atual&.stats(:par_perfeito)&.fetch('melhor', 0).to_i
          view.write(x, y + 2, t(:par_perfeito_recorde, pontos: [recorde, @regras.pontuacao].max), theme[:gema])
          view.write(x, y + 4, t(:par_perfeito_gems, n: Economy::PAR_PERFEITO[:pontos_por_gem]), theme[:sutil])
          if @regras.maior_peca >= Economy::PAR_PERFEITO[:peca_alvo]
            view.write(x, y + 6, t(:par_perfeito_alvo), theme[:ok])
          end
          return unless @regras.encerrado?

          view.write(x, y + 8, t(:par_perfeito_fim), theme[:erro])
          view.write(x, y + 9, t(:continuar_enter), theme[:sutil])
        end
      end
    end
  end
end
