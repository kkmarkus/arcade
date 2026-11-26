# frozen_string_literal: true

module Arcade
  module Games
    module Cobrinha
      # Lógica pura da Cobrinha: sem I/O, determinística com o rng injetado.
      #
      # Coordenadas [x, y]; a cobra é uma lista com a cabeça na posição 0.
      class Regras
        DIRECOES = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] }.freeze
        OPOSTA = { up: :down, down: :up, left: :right, right: :left }.freeze
        FILA_MAX = 3

        # Ticks (a 60/s) entre dois passos, por velocidade configurada.
        VELOCIDADES = { 'lenta' => 11, 'normal' => 8, 'rapida' => 6 }.freeze
        TICKS_MINIMO = 3
        ACELERA_A_CADA = 4 # maçãs

        attr_reader :largura, :altura, :corpo, :direcao, :comida, :macas, :fila

        def initialize(largura:, altura:, rng:, velocidade: 'normal', corpo: nil, direcao: :right)
          @largura = largura
          @altura = altura
          @rng = rng
          @ticks_base = VELOCIDADES.fetch(velocidade, VELOCIDADES['normal'])
          cx = largura / 2
          cy = altura / 2
          @corpo = corpo || [[cx, cy], [cx - 1, cy], [cx - 2, cy]]
          @direcao = direcao
          @fila = []
          @macas = 0
          @viva = true
          @venceu = false
          @comida = sortear_comida
        end

        def viva? = @viva
        def venceu? = @venceu
        def cabeca = @corpo.first

        # Enfileira uma virada; ignora repetições e meia-volta em relação à última direção pedida.
        def virar(dir)
          return false unless DIRECOES.key?(dir)

          ultima = @fila.last || @direcao
          return false if dir == ultima || dir == OPOSTA[ultima] || @fila.size >= FILA_MAX

          @fila << dir
          true
        end

        # Ticks entre passos: fica mais rápido conforme a pontuação.
        def ticks_por_passo
          [@ticks_base - (@macas / ACELERA_A_CADA), TICKS_MINIMO].max
        end

        # Avança uma casa. Retorna :moveu, :comeu, :morreu ou :venceu.
        def passo
          return :morreu unless @viva

          @direcao = @fila.shift if @fila.any?
          dx, dy = DIRECOES[@direcao]
          nova = [cabeca[0] + dx, cabeca[1] + dy]
          comeu = nova == @comida

          # A casa que o rabo está deixando fica livre neste mesmo passo (a menos que a cobra cresça).
          obstaculos = comeu ? @corpo : @corpo[0...-1]
          if fora?(nova) || obstaculos.include?(nova)
            @viva = false
            return :morreu
          end

          @corpo.unshift(nova)
          return mover_sem_crescer unless comeu

          @macas += 1
          @comida = sortear_comida
          return :comeu if @comida

          @venceu = true
          @viva = false
          :venceu
        end

        def livres
          ocupadas = @corpo.to_h { |c| [c, true] }
          (0...@altura).flat_map { |y| (0...@largura).map { |x| [x, y] } }.reject { |c| ocupadas[c] }
        end

        private

        def mover_sem_crescer
          @corpo.pop
          :moveu
        end

        def fora?(pos) = !pos[0].between?(0, @largura - 1) || !pos[1].between?(0, @altura - 1)

        def sortear_comida
          opcoes = livres
          opcoes.empty? ? nil : opcoes[@rng.rand(opcoes.size)]
        end
      end
    end
  end
end
