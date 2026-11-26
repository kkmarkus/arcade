# frozen_string_literal: true

require_relative '../../economy'

module Arcade
  module Games
    module ParPerfeito
      # Lógica pura do Par Perfeito: tabuleiro 4x4; deslizar junta peças iguais.
      # 0 = casa vazia. Cada peça só se junta uma vez por movimento.
      class Regras
        LADO = 4

        attr_reader :tabuleiro, :pontuacao

        # Junta uma linha em direção ao início. Retorna [linha_nova, pontos_ganhos].
        #   [2, 2, 2, 2] -> [4, 4, 0, 0], 8
        #   [4, 4, 8, 0] -> [8, 8, 0, 0], 8   (o 8 novo não se junta com o 8 antigo)
        def self.deslizar_linha(linha)
          pecas = linha.reject(&:zero?)
          nova = []
          ganhos = 0
          i = 0
          while i < pecas.size
            if pecas[i] == pecas[i + 1]
              nova << (pecas[i] * 2)
              ganhos += pecas[i] * 2
              i += 2
            else
              nova << pecas[i]
              i += 1
            end
          end
          [nova + Array.new(linha.size - nova.size, 0), ganhos]
        end

        def initialize(rng:, tabuleiro: nil)
          @rng = rng
          @pontuacao = 0
          @tabuleiro = tabuleiro&.map(&:dup) || Array.new(LADO) { Array.new(LADO, 0) }
          2.times { nascer_peca } if tabuleiro.nil?
        end

        def maior_peca = @tabuleiro.flatten.max

        # Retorna true se algo se moveu (só então nasce uma peça nova).
        def mover(direcao)
          linhas = orientar(@tabuleiro, direcao)
          ganhos = 0
          novas = linhas.map do |linha|
            nova, pontos = self.class.deslizar_linha(linha)
            ganhos += pontos
            nova
          end
          resultado = desorientar(novas, direcao)
          return false if resultado == @tabuleiro

          @tabuleiro = resultado
          @pontuacao += ganhos
          nascer_peca
          true
        end

        def pode_mover?
          return true if @tabuleiro.flatten.include?(0)

          %i[left right up down].any? do |d|
            orientar(@tabuleiro, d).any? { |linha| self.class.deslizar_linha(linha).first != linha }
          end
        end

        def encerrado? = !pode_mover?

        private

        # Transforma o tabuleiro para que a direção vire "esquerda".
        def orientar(tab, direcao)
          case direcao
          when :left then tab.map(&:dup)
          when :right then tab.map(&:reverse)
          when :up then tab.transpose
          when :down then tab.transpose.map(&:reverse)
          else raise ArgumentError, "direção inválida: #{direcao}"
          end
        end

        def desorientar(tab, direcao)
          case direcao
          when :left then tab
          when :right then tab.map(&:reverse)
          when :up then tab.transpose
          when :down then tab.map(&:reverse).transpose
          end
        end

        def nascer_peca
          vazias = []
          @tabuleiro.each_with_index { |linha, y| linha.each_with_index { |v, x| vazias << [x, y] if v.zero? } }
          return if vazias.empty?

          x, y = vazias[@rng.rand(vazias.size)]
          @tabuleiro[y][x] = @rng.rand < Economy::PAR_PERFEITO[:chance_quatro] ? 4 : 2
        end
      end
    end
  end
end
