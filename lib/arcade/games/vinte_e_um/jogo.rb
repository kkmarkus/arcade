# frozen_string_literal: true

require_relative '../../core/game'
require_relative '../../ui/layout'
require_relative '../../ui/chrome'
require_relative '../../ui/widgets'
require_relative '../../economy'
require_relative 'regras'

module Arcade
  module Games
    module VinteEUm
      # Vinte e Um contra o dealer. Fluxo de cada rodada:
      #   :aposta -> :jogando -> (:dobro, se ganhou) -> :resultado
      # A aposta é descontada ao dar as cartas; o retorno é liquidado uma única vez,
      # depois da decisão do Double or Nothing.
      class Jogo < Core::Game
        APOSTAS = Economy::APOSTAS_VINTE_E_UM

        info id: :vinte_e_um, nome: 'Vinte e Um', tipo: :aposta, ordem: 5, aposta_minima: APOSTAS.first,
             descricao: 'Chegue mais perto de 21 que o dealer sem passar. Baralho de 52 cartas, Ás vale 1 ou 11, ' \
                        'dealer para no 17. Ganhou? Arrisque tudo no Double or Nothing.'

        attr_reader :estado, :rodada

        def initialize(ctx:, sessao:, rng: Random.new, modo: :solo, **)
          super(ctx: ctx, rng: rng, modo: modo)
          @sessao = sessao
          @aposta_idx = 0
          @estado = :aposta
          @rodada = nil
          @mensagem = nil
          @concluido = false
        end

        def aposta = APOSTAS[@aposta_idx]
        def finished? = @concluido
        def result = nil
        def resultado_saida = nil

        # Esc só pede confirmação quando há algo em jogo, avisando o que acontece.
        def aviso_saida
          case @estado
          when :jogando then t(:vinte_e_um_sair_jogando, aposta: @rodada.aposta)
          when :dobro then t(:vinte_e_um_sair_dobro, retorno: @rodada.retorno)
          end
        end

        # Sair no meio: paga o que já estava garantido.
        def sair!
          case @estado
          when :jogando then liquidar(0, 'abandonos') # a aposta já descontada fica com a casa
          when :dobro then liquidar(@rodada.retorno, 'dobro_recusado')
          end
          @concluido = true
        end

        def update(events)
          events.each { |e| tecla(e) }
          invalidate! unless events.empty?
        end

        def render(canvas)
          view = UI::Layout.frame(canvas, 80, 24)
          UI::Chrome.header(view, ctx, self.class.info[:nome])
          if @rodada
            desenhar_mao(view, 4, 3, t(:vinte_e_um_dealer), @rodada.dealer, esconder: @estado == :jogando)
            desenhar_mao(view, 4, 10, t(:vinte_e_um_voce), @rodada.jogador)
          end
          desenhar_painel(view, 50, 3)
          desenhar_mensagem(view, 4, 17)
          UI::Chrome.footer(view, ctx, dicas)
        end

        private

        def tecla(e)
          case @estado
          when :aposta, :resultado then tecla_aposta(e)
          when :jogando
            if e.char?('h') || e.key == :down then @rodada.pedir!
            elsif e.char?('p') || e.key == :enter then @rodada.parar!
            end
            fim_da_mao if @rodada.encerrada?
          when :dobro
            if e.char?('s') then dobro_ou_nada
            elsif e.char?('n') || e.key == :enter then liquidar(@rodada.retorno, 'dobro_recusado')
            end
          end
        end

        def tecla_aposta(e)
          case e.key
          when :left then @aposta_idx = (@aposta_idx - 1) % APOSTAS.size
          when :right then @aposta_idx = (@aposta_idx + 1) % APOSTAS.size
          when :enter then distribuir
          end
        end

        def distribuir
          unless @sessao.pode_apostar?(aposta)
            ctx.bell
            return @mensagem = [t(:saldo_insuficiente_aposta, aposta: aposta), :erro]
          end

          @sessao.apostar!(aposta)
          @rodada = Rodada.new(aposta: aposta, rng: rng)
          @mensagem = nil
          @estado = :jogando
          fim_da_mao if @rodada.encerrada?
        end

        def fim_da_mao
          if %i[vitoria blackjack].include?(@rodada.desfecho)
            ctx.bell
            @estado = :dobro
            @mensagem = [t(:"vinte_e_um_#{@rodada.desfecho}", retorno: @rodada.retorno), :ok]
          else
            liquidar(@rodada.retorno, nil)
          end
        end

        def dobro_ou_nada
          ganhou, retorno = Economy.dobro_ou_nada(@rodada.retorno, rng)
          mensagem = if ganhou
                       [t(:vinte_e_um_dobro_ganhou, retorno: retorno), :ok]
                     else
                       [t(:vinte_e_um_dobro_perdeu), :erro]
                     end
          liquidar(retorno, ganhou ? 'dobro_ganhos' : 'dobro_perdidos', mensagem)
        end

        # Liquidação única da rodada.
        def liquidar(retorno, contador, mensagem = nil)
          extras = {}
          extras["#{@rodada.desfecho}s"] = 1 if @rodada.desfecho
          extras[contador] = 1 if contador
          @sessao.liquidar(aposta: @rodada.aposta, retorno: retorno, stats: { extras: extras })
          @estado = :resultado
          @mensagem = mensagem || [mensagem_desfecho(retorno), retorno > @rodada.aposta ? :ok : :aviso]
          ctx.bell
        end

        def mensagem_desfecho(retorno)
          case @rodada.desfecho
          when :empate then t(:vinte_e_um_empate)
          when :derrota then @rodada.jogador.estourou? ? t(:vinte_e_um_estourou) : t(:vinte_e_um_perdeu)
          else t(:vinte_e_um_recebeu, retorno: retorno)
          end
        end

        def dicas
          case @estado
          when :jogando then [['H/↓', t(:vinte_e_um_pedir)], ['P/Enter', t(:vinte_e_um_parar)], ['Esc', t(:sair)]]
          when :dobro then [['S', t(:vinte_e_um_arriscar)], ['N/Enter', t(:vinte_e_um_receber)], ['Esc', t(:sair)]]
          else [['←→', t(:caca_niquel_trocar_aposta)], ['Enter', t(:vinte_e_um_distribuir)], ['Esc', t(:sair)]]
          end
        end

        def desenhar_mao(view, x, y, titulo, mao, esconder: false)
          total = esconder ? '?' : mao.total.to_s
          view.write(x, y, "#{titulo}: #{total}", theme[:titulo])
          mao.cartas.each_with_index do |carta, i|
            desenhar_carta(view, x + (i * 7), y + 1, esconder && i == 1 ? nil : carta)
          end
        end

        def desenhar_carta(view, x, y, carta)
          estilo = if carta.nil? then theme[:sutil]
                   elsif carta.vermelha? then theme[:erro]
                   else theme[:texto]
                   end
          rotulo = carta ? carta.to_s : '??'
          view.write(x, y, '┌────┐', theme[:borda])
          view.write(x, y + 1, '│', theme[:borda])
          view.write(x + 1, y + 1, UI::Text.ljust(rotulo, 4), estilo)
          view.write(x + 5, y + 1, '│', theme[:borda])
          view.write(x, y + 2, '│', theme[:borda])
          view.write(x + 1, y + 2, UI::Text.rjust(rotulo, 4), estilo)
          view.write(x + 5, y + 2, '│', theme[:borda])
          view.write(x, y + 3, '└────┘', theme[:borda])
        end

        def desenhar_painel(view, x, y)
          UI::Widgets.box(view, x, y, 28, 12, theme, title: t(:vinte_e_um_regras))
          r = Economy::VINTE_E_UM[:retorno]
          linhas = [
            t(:vinte_e_um_paga, quando: t(:vinte_e_um_vitoria_rotulo), razao: razao(r[:vitoria] - 1)),
            t(:vinte_e_um_paga, quando: 'Blackjack', razao: razao(r[:blackjack] - 1)),
            t(:vinte_e_um_paga_empate),
            t(:vinte_e_um_dealer_para, n: Economy::VINTE_E_UM[:dealer_para_em]),
            t(:vinte_e_um_dobro_chance, pct: (Economy::VINTE_E_UM[:dobro_ou_nada_chance] * 100).to_i)
          ]
          linhas.each_with_index { |l, i| view.write(x + 2, y + 2 + i, l, theme[:texto]) }
          view.write(x + 2, y + 8, t(:caca_niquel_aposta), theme[:sutil])
          col = x + 2
          APOSTAS.each_with_index do |valor, i|
            col = view.write(col, y + 9, " #{valor} ", i == @aposta_idx ? theme[:selecionado] : theme[:texto]) + 1
          end
        end

        # 11/10 -> "11:10", 1 -> "1:1"
        def razao(valor)
          r = valor.to_r
          "#{r.numerator}:#{r.denominator}"
        end

        def desenhar_mensagem(view, x, y)
          texto, estilo = @mensagem
          view.write(x, y, texto, theme[estilo]) if texto
          view.write(x, y + 1, t(:vinte_e_um_oferta_dobro), theme[:destaque]) if @estado == :dobro
          view.write(x, y + 3, t(:caca_niquel_saldo_sessao, liquido: format('%+d', @sessao.liquido),
                                                            rodadas: @sessao.rodadas), theme[:sutil])
        end
      end
    end
  end
end
