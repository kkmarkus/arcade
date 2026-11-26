# frozen_string_literal: true

require_relative '../palavras'
require_relative '../../economy'

module Arcade
  module Games
    module Forca
      # Lógica pura da Forca: adivinhar a palavra letra por letra antes de completar o boneco.
      class Regras
        TAMANHO_MIN = 5
        TAMANHO_MAX = 12

        attr_reader :entrada, :tentadas, :erros

        def initialize(rng:, palavras: Palavras.padrao, palavra: nil)
          @entrada = if palavra
                       palavras.buscar(palavra) || raise(ArgumentError, "palavra fora do banco: #{palavra}")
                     else
                       candidatas = palavras.sorteaveis.select do |e|
                         e.normal.length.between?(TAMANHO_MIN, TAMANHO_MAX)
                       end
                       candidatas[rng.rand(candidatas.size)]
                     end
          @tentadas = []
          @erros = 0
        end

        def resposta = @entrada.normal
        def categoria = @entrada.categoria
        def erros_max = Economy::FORCA[:erros_max]
        def vidas = erros_max - @erros

        # Retorna :acertou, :errou, :repetida, :invalida ou :encerrado.
        def chutar(letra)
          return :encerrado if encerrado?

          letra = Palavras.normalizar(letra)
          return :invalida unless letra.match?(/\A[A-Z]\z/)
          return :repetida if @tentadas.include?(letra)

          @tentadas << letra
          return :acertou if resposta.include?(letra)

          @erros += 1
          :errou
        end

        def venceu? = resposta.chars.all? { |c| @tentadas.include?(c) }
        def perdeu? = @erros >= erros_max
        def encerrado? = venceu? || perdeu?

        # Palavra com acentos originais; letras ainda escondidas viram "_" (ou aparecem no fim).
        def mascara(revelar: false)
          original = @entrada.palavra.upcase.chars
          original.zip(resposta.chars).map { |orig, norm| revelar || @tentadas.include?(norm) ? orig : '_' }
        end

        def letras_erradas = @tentadas.reject { |l| resposta.include?(l) }
      end

      # Desenho original em 7 estágios (0 = só a estrutura, 6 = boneco completo).
      module Desenho
        BASE = [
          '  ┏━━━━━━┓  ',
          '  ┃      ┇  ',
          '  ┃         ',
          '  ┃         ',
          '  ┃         ',
          '  ┃         ',
          '━━┻━━━━━━━━ '
        ].freeze

        # [linha, coluna, texto] acrescentados a cada erro.
        PARTES = [
          [[2, 9, '◯']],
          [[3, 9, '┃']],
          [[3, 8, '╱']],
          [[3, 10, '╲']],
          [[4, 8, '╱']],
          [[4, 10, '╲']]
        ].freeze

        module_function

        def linhas(erros)
          tela = BASE.map(&:dup)
          PARTES.first(erros).flatten(1).each do |linha, coluna, texto|
            tela[linha][coluna, texto.length] = texto
          end
          tela
        end
      end
    end
  end
end
