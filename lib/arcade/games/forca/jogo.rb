# frozen_string_literal: true

require_relative '../../core/game'
require_relative '../../ui/layout'
require_relative '../../ui/chrome'
require_relative '../../ui/widgets'
require_relative '../../economy'
require_relative 'regras'

module Arcade
  module Games
    module Forca
      # Tela da Forca: categoria como dica, desenho que cresce a cada erro.
      class Jogo < Core::Game
        info id: :forca, nome: 'Forca', tipo: :habilidade, ordem: 7,
             descricao: 'Descubra a palavra letra por letra. A categoria é a dica. ' \
                        'Seis erros completam o boneco. Acentos não importam.'

        ALFABETO = ('A'..'Z').to_a.freeze

        attr_reader :regras

        def initialize(ctx:, rng: Random.new, modo: :solo, palavra: nil, **)
          super(ctx: ctx, rng: rng, modo: modo)
          @regras = Regras.new(rng: rng, palavra: palavra)
          @aviso = nil
          @concluido = false
        end

        def update(events)
          events.each { |e| tecla(e) }
          invalidate! unless events.empty?
        end

        def finished? = @concluido

        def result
          premio = Economy.premio_forca(erros: @regras.erros, letras: @regras.resposta.length,
                                        venceu: @regras.venceu?)
          { gems: premio[:gems], pontos: premio[:pontos],
            stats: { vitoria: premio[:vitoria], extras: { 'erros' => @regras.erros } } }
        end

        def render(canvas)
          view = UI::Layout.frame(canvas, 80, 24)
          UI::Chrome.header(view, ctx, t(:forca_titulo, vidas: @regras.vidas))
          Desenho.linhas(@regras.erros).each_with_index do |linha, i|
            view.write(6, 4 + i, linha, theme[@regras.perdeu? ? :erro : :texto])
          end
          view.write(26, 4, t(:forca_categoria, categoria: @regras.categoria.capitalize), theme[:destaque])
          view.write(26, 7, @regras.mascara(revelar: @regras.encerrado?).join(' '), theme[:titulo])
          desenhar_alfabeto(view, 26, 10)
          view.write(26, 13, t(:forca_erradas, letras: @regras.letras_erradas.join(' ')), theme[:sutil])
          desenhar_aviso(view, 26, 16)
          UI::Chrome.footer(view, ctx, [['A-Z', t(:forca_chutar_letra)], ['Esc', t(:sair)]])
        end

        private

        def tecla(e)
          return @concluido = true if @regras.encerrado?
          return unless e.char?

          @aviso = case @regras.chutar(e.char)
                   when :repetida then [t(:forca_repetida), :aviso]
                   when :errou
                     ctx.bell
                     nil
                   end
          ctx.bell if @regras.encerrado?
        end

        def desenhar_alfabeto(view, x, y)
          ALFABETO.each_with_index do |letra, i|
            estilo = if !@regras.tentadas.include?(letra) then theme[:texto]
                     elsif @regras.resposta.include?(letra) then theme[:ok]
                     else theme[:sutil]
                     end
            texto = @regras.tentadas.include?(letra) && !@regras.resposta.include?(letra) ? '·' : letra
            view.write(x + ((i % 13) * 3), y + (i / 13), texto, estilo)
          end
        end

        def desenhar_aviso(view, x, y)
          if @regras.encerrado?
            texto = @regras.venceu? ? t(:forca_venceu) : t(:forca_perdeu)
            view.write(x, y, texto, theme[@regras.venceu? ? :ok : :erro])
            view.write(x, y + 1, t(:continuar_enter), theme[:sutil])
          elsif @aviso
            view.write(x, y, @aviso.first, theme[@aviso.last])
          end
        end
      end
    end
  end
end
