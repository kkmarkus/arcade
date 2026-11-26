# frozen_string_literal: true

require_relative '../../core/game'
require_relative '../../ui/layout'
require_relative '../../ui/chrome'
require_relative '../../ui/widgets'
require_relative '../../economy'

module Arcade
  module Games
    module CacaNiquel
      # Caça-Níquel de 3 rolos. O resultado é sorteado e liquidado ANTES da animação;
      # a animação só revela, rolo a rolo, o que já foi decidido.
      class Jogo < Core::Game
        APOSTAS = Economy::APOSTAS_CACA_NIQUEL
        SIMBOLOS = Economy::SIMBOLOS_CACA_NIQUEL.to_h { |s| [s[:id], s[:emoji]] }.freeze
        PARADAS = [40, 65, 90].freeze # tick em que cada rolo para

        info id: :caca_niquel, nome: 'Caça-Níquel', tipo: :aposta, ordem: 4, aposta_minima: APOSTAS.first,
             descricao: 'Três rolos, apostas de 10, 50 ou 100 gems. A tabela de pagamentos fica ao lado ' \
                        'e mostra o retorno médio real da máquina.'

        attr_reader :rolos, :estado

        def initialize(ctx:, sessao:, rng: Random.new, modo: :solo, **)
          super(ctx: ctx, rng: rng, modo: modo)
          @sessao = sessao
          @aposta_idx = 0
          @estado = :pronto
          @rolos = %i[cereja limao uva]
          @tick = 0
          @recompensa = nil
          @aviso = nil
          @concluido = false
        end

        def handles_escape? = true
        def aviso_saida = nil
        def aposta = APOSTAS[@aposta_idx]
        def finished? = @concluido
        def result = nil
        def resultado_saida = nil

        def update(events)
          if @estado == :girando
            @tick += 1
            @tick = PARADAS.last if events.any?
            terminar_giro if @tick >= PARADAS.last
            invalidate!
            return
          end
          events.each { |e| tecla(e) }
          invalidate! unless events.empty?
        end

        def render(canvas)
          view = UI::Layout.frame(canvas, 80, 24)
          saldo = @estado == :girando ? @saldo_antes : nil
          UI::Chrome.header(view, ctx, info_nome, gems: saldo)
          desenhar_rolos(view, 4, 4)
          desenhar_apostas(view, 4, 12)
          desenhar_mensagem(view, 4, 15)
          desenhar_tabela(view, 44, 3)
          UI::Chrome.footer(view, ctx, [['←→', t(:caca_niquel_trocar_aposta)], ['Enter', t(:caca_niquel_girar)],
                                        ['Esc', t(:sair)]])
        end

        private

        def info_nome = self.class.info[:nome]

        def tecla(e)
          case e.key
          when :left then @aposta_idx = (@aposta_idx - 1) % APOSTAS.size
          when :right then @aposta_idx = (@aposta_idx + 1) % APOSTAS.size
          when :enter then girar
          when :esc then @concluido = true
          when :char then girar if e.char == ' '
          end
        end

        def girar
          unless @sessao.pode_apostar?(aposta)
            ctx.bell
            return @aviso = [t(:saldo_insuficiente_aposta, aposta: aposta), :erro]
          end

          @saldo_antes = @sessao.saldo
          @sessao.apostar!(aposta)
          @rolos = Economy.caca_niquel_sortear(rng)
          retorno = Economy.caca_niquel_retorno(@rolos, aposta)
          @recompensa = @sessao.liquidar(aposta: aposta, retorno: retorno,
                                         stats: { extras: { 'giros' => 1 } })
          @estado = :girando
          @tick = 0
          @aviso = nil
        end

        def terminar_giro
          @estado = :pronto
          @aviso = if @recompensa.gems.positive?
                     ctx.bell
                     [t(:caca_niquel_ganhou, gems: @recompensa.gems), :ok]
                   else
                     [t(:caca_niquel_perdeu), :sutil]
                   end
        end

        # Símbolo exibido em cada rolo: parado mostra o resultado; girando, roda pela faixa.
        def simbolo_visivel(i)
          return SIMBOLOS[@rolos[i]] if @estado != :girando || @tick >= PARADAS[i]

          lista = SIMBOLOS.values
          lista[((@tick / 3) + (i * 2)) % lista.size]
        end

        def desenhar_rolos(view, x0, y0)
          UI::Widgets.box(view, x0, y0, 38, 7, theme, title: t(:caca_niquel_rolos))
          3.times do |i|
            x = x0 + 3 + (i * 12)
            parado = @estado != :girando || @tick >= PARADAS[i]
            UI::Widgets.box(view, x, y0 + 1, 8, 5, theme, style: parado ? :titulo : :borda)
            view.write(x + 3, y0 + 3, simbolo_visivel(i), theme[:texto])
          end
        end

        def desenhar_apostas(view, x0, y0)
          view.write(x0, y0, t(:caca_niquel_aposta), theme[:sutil])
          col = x0 + 9
          APOSTAS.each_with_index do |valor, i|
            texto = " 💎 #{valor} "
            col = view.write(col, y0, texto, i == @aposta_idx ? theme[:selecionado] : theme[:texto]) + 2
          end
        end

        def desenhar_mensagem(view, x0, y0)
          return if @estado == :girando

          texto, estilo = @aviso
          view.write(x0, y0, texto, theme[estilo]) if texto
          view.write(x0, y0 + 2, t(:caca_niquel_saldo_sessao, liquido: format('%+d', @sessao.liquido),
                                                              rodadas: @sessao.rodadas), theme[:sutil])
        end

        # Lê a MESMA tabela usada no cálculo (Economy::PAGAMENTOS_CACA_NIQUEL).
        def desenhar_tabela(view, x0, y0)
          linhas = Economy::PAGAMENTOS_CACA_NIQUEL
          UI::Widgets.box(view, x0, y0, 34, linhas.size + 6, theme, title: t(:caca_niquel_pagamentos))
          linhas.each_with_index do |regra, i|
            emoji = SIMBOLOS.fetch(regra[:simbolo])
            combo = regra[:tipo] == :tres ? emoji * 3 : "#{emoji * 2} #{t(:caca_niquel_qualquer)}"
            destaque = @estado != :girando && @recompensa && Economy.caca_niquel_regra(@rolos) == regra
            view.write(x0 + 2, y0 + 2 + i, UI::Text.ljust(combo, 24), theme[destaque ? :ok : :texto])
            view.write(x0 + 27, y0 + 2 + i, "x#{regra[:mult]}", theme[destaque ? :ok : :gema])
          end
          rtp = (Economy.caca_niquel_rtp_exato * 100).to_f
          view.write(x0 + 2, y0 + linhas.size + 3, t(:caca_niquel_rtp, rtp: format('%.2f', rtp).tr('.', ',')),
                     theme[:sutil])
        end
      end
    end
  end
end
