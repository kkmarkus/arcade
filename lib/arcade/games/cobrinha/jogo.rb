# frozen_string_literal: true

require_relative '../../core/game'
require_relative '../../ui/layout'
require_relative '../../ui/chrome'
require_relative '../../ui/widgets'
require_relative '../../economy'
require_relative 'regras'

module Arcade
  module Games
    module Cobrinha
      # Tela/controle da Cobrinha. A grade se adapta ao tamanho do terminal.
      class Jogo < Core::Game
        info id: :cobrinha, nome: 'Cobrinha', tipo: :habilidade, ordem: 1,
             descricao: 'Coma as maçãs, cresça e não bata nas paredes nem em você. ' \
                        'Fica mais rápida a cada 4 maçãs. Setas ou WASD; P pausa.'

        CELULA = 2 # colunas por casa (deixa a grade "quadrada")
        TECLAS = { 'w' => :up, 's' => :down, 'a' => :left, 'd' => :right }.freeze
        ESPERA_FIM = 90 # ticks mostrando a batida antes de ir ao resultado

        attr_reader :regras

        def initialize(ctx:, rng: Random.new, modo: :solo, tamanho: nil, **)
          super(ctx: ctx, rng: rng, modo: modo)
          largura, altura = tamanho || grade_para(ctx.terminal&.size || [80, 24])
          @regras = Regras.new(largura: largura, altura: altura, rng: rng,
                               velocidade: ctx.config['velocidade'].to_s)
          @ticks = 0
          @pausado = false
          @fim_ticks = nil
        end

        def self.grade_para((cols, rows))
          [((cols - 4) / CELULA).clamp(10, 40), (rows - 6).clamp(8, 22)]
        end

        def grade_para(size) = self.class.grade_para(size)

        def update(events)
          return atualizar_fim(events) if @fim_ticks

          events.each { |e| tecla(e) }
          return if @pausado

          @ticks += 1
          return if @ticks < @regras.ticks_por_passo

          @ticks = 0
          case @regras.passo
          when :comeu then ctx.bell
          when :morreu, :venceu
            ctx.bell
            @fim_ticks = 0
          end
          invalidate!
        end

        def finished? = !@fim_ticks.nil? && @fim_ticks >= ESPERA_FIM

        def result
          premio = Economy.premio_cobrinha(@regras.macas)
          { gems: premio[:gems], pontos: premio[:pontos],
            stats: { vitoria: premio[:vitoria], extras: { 'macas' => @regras.macas } } }
        end

        def render(canvas)
          w = (@regras.largura * CELULA) + 2
          h = @regras.altura + 2
          view = UI::Layout.frame(canvas, [w + 4, 80].max, h + 4)
          UI::Chrome.header(view, ctx, t(:cobrinha_titulo, macas: @regras.macas, meta: Economy::COBRINHA[:meta_vitoria]))
          ox = (view.width - w) / 2
          UI::Widgets.box(view, ox, 2, w, h, theme)
          desenhar_grade(view, ox + 1, 3)
          mensagem(view, ox, w, h)
          rodape(view)
        end

        private

        def tecla(e)
          dir = e.char? ? TECLAS[e.char.downcase] : e.key
          if e.char?('p')
            @pausado = !@pausado
            invalidate!
          elsif dir && !@pausado
            @regras.virar(dir)
          end
        end

        def atualizar_fim(events)
          @fim_ticks += 1
          @fim_ticks = ESPERA_FIM if @fim_ticks > 15 && !events.empty?
        end

        def desenhar_grade(view, x0, y0)
          @regras.corpo.each_with_index do |(x, y), i|
            glifo = i.zero? ? '██' : '▓▓'
            view.write(x0 + (x * CELULA), y0 + y, glifo, i.zero? ? theme[:ok] : theme[:corpo])
          end
          return unless @regras.comida

          fx, fy = @regras.comida
          view.write(x0 + (fx * CELULA), y0 + fy, '🍎', theme[:erro])
        end

        def mensagem(view, ox, w, h)
          texto = if @fim_ticks then @regras.venceu? ? t(:cobrinha_lotou) : t(:cobrinha_bateu)
                  elsif @pausado then t(:pausado)
                  end
          return unless texto

          caixa = " #{texto} "
          view.write(ox + ((w - UI::Text.width(caixa)) / 2), 2 + (h / 2), caixa, theme[:selecionado])
        end

        def rodape(view)
          UI::Chrome.footer(view, ctx, [['←↑↓→/WASD', t(:mover)], ['P', t(:pausar)], ['Esc', t(:sair)]])
        end
      end
    end
  end
end
