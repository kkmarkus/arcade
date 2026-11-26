# frozen_string_literal: true

require_relative '../../core/game'
require_relative '../../ui/layout'
require_relative '../../ui/chrome'
require_relative '../../ui/animation'
require_relative '../../economy'
require_relative 'regras'

module Arcade
  module Games
    module Quina
      # Tela do Quina: grade 6×5, teclado na tela e revelação letra a letra.
      class Jogo < Core::Game
        info id: :quina, nome: 'Quina', tipo: :habilidade, ordem: 2,
             descricao: 'Descubra a palavra de 5 letras em até 6 tentativas. ' \
                        '[A] = letra no lugar certo, (A) = está na palavra em outro lugar. ' \
                        'Acentos não importam.'

        TECLADO = %w[QWERTYUIOP ASDFGHJKL ZXCVBNM].freeze
        TICKS_POR_LETRA = 6

        attr_reader :regras

        def initialize(ctx:, rng: Random.new, modo: :solo, resposta: nil, **)
          super(ctx: ctx, rng: rng, modo: modo)
          @regras = Regras.new(rng: rng, resposta: resposta)
          @digitado = +''
          @aviso = nil
          @revelando = nil
          @concluido = false
        end

        def update(events)
          if @revelando
            avancar_revelacao(events)
            return
          end
          events.each { |e| tecla(e) }
          invalidate! unless events.empty?
        end

        def finished? = @concluido

        def result
          tentativas = @regras.acertou? ? @regras.tentativas.size : nil
          premio = Economy.premio_quina(tentativas)
          { gems: premio[:gems], pontos: premio[:pontos],
            stats: { vitoria: premio[:vitoria], extras: { 'tentativas' => @regras.tentativas.size } } }
        end

        def render(canvas)
          view = UI::Layout.frame(canvas, 80, 24)
          UI::Chrome.header(view, ctx, t(:quina_titulo, restantes: @regras.restantes))
          desenhar_grade(view, 12, 3)
          desenhar_teclado(view, 42, 4)
          desenhar_aviso(view)
          UI::Chrome.footer(view, ctx, [['A-Z', t(:digitar)], ['⌫', t(:apagar)], ['Enter', t(:chutar)],
                                        ['Esc', t(:sair)]])
        end

        private

        def tecla(e)
          return @concluido = true if @regras.encerrado?

          case e.key
          when :enter then enviar
          when :backspace then @digitado = @digitado[0...-1]
          when :char
            letra = Palavras.normalizar(e.char)
            if letra.match?(/\A[A-Z]\z/) && @digitado.length < Regras::TAMANHO
              @digitado << letra
              @aviso = nil
            end
          end
        end

        def enviar
          case @regras.chutar(@digitado)
          when :ok
            @digitado = +''
            @aviso = nil
            @revelando = UI::Animation.new(TICKS_POR_LETRA * Regras::TAMANHO)
          when :tamanho then aviso(:quina_curta)
          when :desconhecida then aviso(:quina_desconhecida)
          end
        end

        def aviso(chave)
          ctx.bell
          @aviso = [t(chave), :erro]
        end

        def avancar_revelacao(events)
          @revelando.skip! unless events.empty?
          @revelando.update
          invalidate!
          return unless @revelando.done?

          @revelando = nil
          fim_de_jogo if @regras.encerrado?
        end

        def fim_de_jogo
          ctx.bell
          @aviso = if @regras.acertou?
                     [t(:quina_acertou, n: @regras.tentativas.size), :ok]
                   else
                     [t(:quina_era, palavra: @regras.resposta_exibicao), :aviso]
                   end
        end

        # Cada casa: "[A]" certa, "(A)" presente, " a " ausente — legível mesmo sem cores.
        def casa(letra, estado)
          case estado
          when :certa then ["[#{letra}]", theme[:bloco_verde]]
          when :presente then ["(#{letra})", theme[:bloco_amarelo]]
          when :ausente then [" #{letra.downcase} ", theme[:bloco_cinza]]
          else [letra ? " #{letra} " : ' · ', theme[:destaque]]
          end
        end

        def desenhar_grade(view, x0, y0)
          Regras::TENTATIVAS.times do |linha|
            y = y0 + (linha * 2)
            letras, estados = linha_da_grade(linha)
            Regras::TAMANHO.times do |i|
              texto, estilo = casa(letras[i], estados[i])
              view.write(x0 + (i * 4), y, texto, estilo)
            end
          end
        end

        def linha_da_grade(linha)
          tentativa = @regras.tentativas[linha]
          if tentativa
            visiveis = Regras::TAMANHO
            visiveis = @revelando.reveal(Regras::TAMANHO) if @revelando && linha == @regras.tentativas.size - 1
            estados = tentativa.avaliacao.each_with_index.map { |av, i| i < visiveis ? av : nil }
            [tentativa.palavra.chars, estados]
          elsif linha == @regras.tentativas.size && !@regras.encerrado?
            [@digitado.chars, []]
          else
            [[], []]
          end
        end

        def desenhar_teclado(view, x0, y0)
          # Durante a revelação o teclado ainda não "sabe" do último chute.
          ate = @revelando ? @regras.tentativas.size - 1 : @regras.tentativas.size
          estado = @regras.teclado(ate: ate)
          TECLADO.each_with_index do |fileira, r|
            fileira.chars.each_with_index do |letra, i|
              texto, estilo = casa(letra, estado[letra])
              view.write(x0 + r + (i * 3), y0 + (r * 2), texto, estilo)
            end
          end
          legenda(view, x0, y0 + 7)
        end

        def legenda(view, x, y)
          view.write(x, y, "[A] #{t(:quina_certa)}", theme[:sutil])
          view.write(x, y + 1, "(A) #{t(:quina_presente)}", theme[:sutil])
          view.write(x, y + 2, " a  #{t(:quina_ausente)}", theme[:sutil])
        end

        def desenhar_aviso(view)
          texto, estilo = @aviso
          view.write(12, 18, t(:continuar_enter), theme[:sutil]) if @regras.encerrado? && !@revelando
          return unless texto

          view.write(12, 16, texto, theme[estilo])
        end
      end
    end
  end
end
