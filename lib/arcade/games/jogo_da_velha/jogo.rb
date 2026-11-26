# frozen_string_literal: true

require_relative '../../core/game'
require_relative '../../ui/layout'
require_relative '../../ui/chrome'
require_relative '../../economy'
require_relative 'regras'

module Arcade
  module Games
    module JogoDaVelha
      # Jogo da Velha contra a IA (3 níveis) ou 2 jogadores no mesmo teclado.
      class Jogo < Core::Game
        info id: :jogo_da_velha, nome: 'Jogo da Velha', tipo: :habilidade, ordem: 3,
             modos: %i[solo dois_jogadores],
             descricao: 'Três em linha vence. Jogue contra o computador (fácil, médio ou impossível) ' \
                        'ou com outra pessoa. Use as setas + Enter ou digite a casa, ex.: B2.',
             opcoes: [
               { chave: :modo, titulo: :velha_modo,
                 valores: [%i[solo velha_contra_ia], %i[dois_jogadores velha_dois_jogadores]] },
               { chave: :dificuldade, titulo: :velha_dificuldade, se: { modo: :solo },
                 valores: [%i[facil facil], %i[medio medio], %i[impossivel impossivel]] }
             ]

        ESPERA_IA = 24 # ticks "pensando" antes da jogada do computador
        HUMANO = :x
        COMPUTADOR = :o

        attr_reader :regras, :dificuldade

        def initialize(ctx:, rng: Random.new, modo: :solo, dificuldade: :medio, **)
          super(ctx: ctx, rng: rng, modo: modo)
          @dificuldade = dificuldade
          @regras = Regras.new
          @cursor = 4
          @digitado = +''
          @espera = 0
          @concluido = false
        end

        def contra_ia? = modo != :dois_jogadores

        def update(events)
          return @concluido = true if @regras.encerrado? && !events.empty?
          return vez_da_ia if contra_ia? && @regras.vez == COMPUTADOR && !@regras.encerrado?

          events.each { |e| tecla(e) }
          invalidate! unless events.empty?
        end

        def finished? = @concluido

        def result
          return { gems: 0, pontos: 0, stats: { vitoria: false } } unless contra_ia?

          premio = Economy.premio_velha(desfecho, @dificuldade)
          { gems: premio[:gems], pontos: premio[:pontos],
            stats: { vitoria: premio[:vitoria], extras: { "#{desfecho}_#{@dificuldade}" => 1 } } }
        end

        def desfecho
          return :empate if @regras.empate?

          @regras.vencedor == HUMANO ? :vitoria : :derrota
        end

        def render(canvas)
          view = UI::Layout.frame(canvas, 80, 24)
          titulo = contra_ia? ? t(:velha_titulo_ia, nivel: t(@dificuldade)) : t(:velha_titulo_dois)
          UI::Chrome.header(view, ctx, titulo)
          desenhar_tabuleiro(view, 25, 4)
          view.write(25, 17, status, theme[@regras.encerrado? ? :destaque : :texto])
          view.write(25, 18, t(:continuar_enter), theme[:sutil]) if @regras.encerrado?
          view.write(25, 19, "#{t(:velha_digitada)} #{@digitado}", theme[:sutil]) unless @digitado.empty?
          UI::Chrome.footer(view, ctx, [['←↑↓→', t(:mover)], ['Enter', t(:jogar)], ['A1..C3', t(:digitar)],
                                        ['Esc', t(:sair)]])
        end

        private

        def tecla(e)
          case e.key
          when :up, :down, :left, :right then mover_cursor(e.key)
          when :enter then jogar(@cursor)
          when :backspace then @digitado = +''
          when :char then digitar(e.char)
          end
        end

        def mover_cursor(dir)
          linha, coluna = @cursor.divmod(3)
          case dir
          when :up then linha = (linha - 1) % 3
          when :down then linha = (linha + 1) % 3
          when :left then coluna = (coluna - 1) % 3
          when :right then coluna = (coluna + 1) % 3
          end
          @cursor = (linha * 3) + coluna
        end

        def digitar(char)
          @digitado = char.upcase.match?(/[ABC]/) ? char.upcase : @digitado + char
          return unless @digitado.length >= 2

          casa = Regras.casa(@digitado)
          @digitado = +''
          return unless casa

          @cursor = casa
          jogar(casa)
        end

        def jogar(casa)
          return ctx.bell unless @regras.jogar!(casa)

          @espera = 0
          ctx.bell if @regras.encerrado?
        end

        def vez_da_ia
          @espera += 1
          return if @espera < ESPERA_IA

          casa = IA.jogada(@regras.tabuleiro, COMPUTADOR, @dificuldade, rng)
          @regras.jogar!(casa)
          ctx.bell if @regras.encerrado?
          invalidate!
        end

        def status
          if @regras.encerrado?
            return t(:velha_empate) if @regras.empate?
            return t(:velha_venceu, quem: @regras.vencedor.to_s.upcase) unless contra_ia?

            return @regras.vencedor == HUMANO ? t(:velha_voce_venceu) : t(:velha_computador_venceu)
          end
          return t(:velha_pensando) if contra_ia? && @regras.vez == COMPUTADOR

          t(:velha_vez, quem: @regras.vez.to_s.upcase)
        end

        # Tabuleiro 3×3 com casas de 7×3, rótulos A-C nas linhas e 1-3 nas colunas.
        def desenhar_tabuleiro(view, x0, y0)
          vitoria = Regras.linha_vencedora(@regras.tabuleiro) || []
          3.times { |c| view.write(x0 + 5 + (c * 8), y0, (c + 1).to_s, theme[:sutil]) }
          3.times do |l|
            y = y0 + 2 + (l * 4)
            view.write(x0, y, ('A'.ord + l).chr, theme[:sutil])
            3.times do |c|
              i = (l * 3) + c
              desenhar_casa(view, x0 + 2 + (c * 8), y - 1, i, vitoria.include?(i))
            end
            view.write(x0 + 2, y + 2, '───────┼───────┼───────', theme[:borda]) if l < 2
          end
          3.times do |l|
            (1..3).each { |dy| [9, 17].each { |dx| view.write(x0 + dx, y0 + dy + (l * 4), '│', theme[:borda]) } }
          end
        end

        def desenhar_casa(view, x, y, indice, destaque)
          marca = @regras.tabuleiro[indice]
          simbolo = { x: 'X', o: 'O' }.fetch(marca, ' ')
          estilo = if destaque then theme[:ok]
                   elsif marca == :x then theme[:destaque]
                   elsif marca == :o then theme[:aviso]
                   else theme[:sutil]
                   end
          selecionada = indice == @cursor && !@regras.encerrado?
          texto = if selecionada
                    "[ #{simbolo == ' ' ? '·' : simbolo} ]"
                  else
                    "  #{simbolo}  "
                  end
          view.write(x + 1, y + 1, texto, selecionada ? theme[:selecionado] : estilo)
          view.write(x + 1, y + 1, texto, estilo) if destaque
        end
      end
    end
  end
end
