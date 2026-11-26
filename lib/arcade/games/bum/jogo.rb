# frozen_string_literal: true

require_relative '../../core/game'
require_relative '../../ui/layout'
require_relative '../../ui/chrome'
require_relative '../../ui/widgets'
require_relative '../../economy'
require_relative 'regras'

module Arcade
  module Games
    module Bum
      # Tela do Bum!: cursor pelas setas, Enter abre, F marca bandeira.
      class Jogo < Core::Game
        info id: :bum, nome: 'Bum!', tipo: :habilidade, ordem: 6,
             descricao: 'Abra todas as casas sem pisar numa mina. Os números contam as minas vizinhas. ' \
                        'A primeira casa é sempre segura. Quanto mais rápido, mais pontos.',
             opcoes: [
               { chave: :tamanho, titulo: :bum_tamanho,
                 valores: [%i[pequeno bum_pequeno], %i[medio bum_medio], %i[grande bum_grande]] }
             ]

        CELULA = 2
        CORES = { 1 => :destaque, 2 => :ok, 3 => :erro, 4 => :gema, 5 => :aviso, 6 => :destaque, 7 => :titulo,
                  8 => :sutil }.freeze

        attr_reader :regras, :tamanho

        def initialize(ctx:, rng: Random.new, modo: :solo, tamanho: :pequeno, **)
          super(ctx: ctx, rng: rng, modo: modo)
          @tamanho = tamanho
          @regras = Regras.new(tamanho: tamanho, rng: rng)
          @cx = @regras.largura / 2
          @cy = @regras.altura / 2
          @ticks = 0
          @concluido = false
        end

        def segundos = @ticks / ctx.tick_rate

        def update(events)
          if @regras.encerrado?
            @concluido = true unless events.empty?
            return
          end
          if @regras.iniciado?
            antes = segundos
            @ticks += 1
            invalidate! if segundos != antes
          end
          events.each { |e| tecla(e) }
          invalidate! unless events.empty?
        end

        def finished? = @concluido

        def result
          premio = Economy.premio_bum(@tamanho, segundos, venceu: @regras.venceu?)
          { gems: premio[:gems], pontos: premio[:pontos],
            stats: { vitoria: premio[:vitoria], extras: { "segundos_#{@tamanho}" => segundos } } }
        end

        def render(canvas)
          w = (@regras.largura * CELULA) + 2
          h = @regras.altura + 2
          view = UI::Layout.frame(canvas, 80, [h + 6, 24].max)
          UI::Chrome.header(view, ctx, t(:bum_titulo, minas: @regras.minas_restantes, tempo: segundos))
          ox = (view.width - w) / 2
          UI::Widgets.box(view, ox, 2, w, h, theme)
          @regras.altura.times do |y|
            @regras.largura.times { |x| desenhar_casa(view, ox + 1 + (x * CELULA), 3 + y, x, y) }
          end
          mensagem(view, 2 + (h / 2))
          UI::Chrome.footer(view, ctx, [['←↑↓→', t(:mover)], ['Enter/Espaço', t(:bum_abrir)],
                                        ['F', t(:bum_bandeira)], ['Esc', t(:sair)]])
        end

        private

        def tecla(e)
          case e.key
          when :up then @cy = (@cy - 1) % @regras.altura
          when :down then @cy = (@cy + 1) % @regras.altura
          when :left then @cx = (@cx - 1) % @regras.largura
          when :right then @cx = (@cx + 1) % @regras.largura
          when :enter then abrir
          when :char
            if e.char == ' ' then abrir
            elsif e.char?('f') then @regras.alternar_bandeira(@cx, @cy)
            end
          end
        end

        def abrir
          case @regras.abrir(@cx, @cy)
          when :explodiu, :venceu then ctx.bell
          end
        end

        def desenhar_casa(view, x, y, cx, cy)
          texto, estilo = aparencia(cx, cy)
          estilo = theme[:selecionado] if cx == @cx && cy == @cy && !@regras.encerrado?
          view.write(x, y, texto, estilo)
        end

        def aparencia(cx, cy)
          if @regras.aberta?(cx, cy)
            n = @regras.numero(cx, cy)
            return n.zero? ? ['  ', theme[:texto]] : [" #{n}", theme[CORES[n]]]
          end
          if @regras.encerrado? && @regras.mina?(cx, cy)
            return ['💥', theme[:erro]] if @regras.explodiu == [cx, cy]
            return ['🚩', theme[:ok]] if @regras.bandeira?(cx, cy)

            return ['💣', theme[:erro]]
          end
          return ['❌', theme[:erro]] if @regras.encerrado? && @regras.bandeira?(cx, cy) # bandeira errada
          return ['🚩', theme[:aviso]] if @regras.bandeira?(cx, cy)

          ['░░', theme[:borda]]
        end

        def mensagem(view, y)
          return unless @regras.encerrado?

          texto = @regras.venceu? ? t(:bum_venceu, tempo: segundos) : t(:bum_explodiu)
          UI::Widgets.centered(view, y, " #{texto} ", theme[:selecionado], width: view.width)
          UI::Widgets.centered(view, y + 1, " #{t(:continuar_enter)} ", theme[:selecionado], width: view.width)
        end
      end
    end
  end
end
