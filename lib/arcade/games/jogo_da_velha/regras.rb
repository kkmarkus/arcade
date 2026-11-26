# frozen_string_literal: true

module Arcade
  module Games
    module JogoDaVelha
      # Tabuleiro com índices 0..8 (linha A = 0..2, B = 3..5, C = 6..8).
      class Regras
        LINHAS = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]].freeze
        OUTRO = { x: :o, o: :x }.freeze

        attr_reader :tabuleiro, :vez

        def self.vencedor(tab)
          LINHAS.each do |a, b, c|
            return tab[a] if tab[a] && tab[a] == tab[b] && tab[a] == tab[c]
          end
          nil
        end

        def self.linha_vencedora(tab) = LINHAS.find { |a, b, c| tab[a] && tab[a] == tab[b] && tab[a] == tab[c] }
        def self.livres(tab) = (0..8).select { |i| tab[i].nil? }

        # "B2" -> 4. Aceita minúsculas; retorna nil se inválido.
        def self.casa(texto)
          m = texto.to_s.strip.upcase.match(/\A([ABC])([123])\z/)
          m && (((m[1].ord - 'A'.ord) * 3) + (m[2].to_i - 1))
        end

        def self.nome_casa(indice) = "#{('A'.ord + (indice / 3)).chr}#{(indice % 3) + 1}"

        def initialize(tabuleiro: Array.new(9), vez: :x)
          @tabuleiro = tabuleiro.dup
          @vez = vez
        end

        def jogar!(indice)
          return false if encerrado? || !indice.between?(0, 8) || @tabuleiro[indice]

          @tabuleiro[indice] = @vez
          @vez = OUTRO[@vez]
          true
        end

        def vencedor = self.class.vencedor(@tabuleiro)
        def livres = self.class.livres(@tabuleiro)
        def empate? = vencedor.nil? && livres.empty?
        def encerrado? = !vencedor.nil? || livres.empty?
      end

      # Adversário do computador.
      #   facil:      joga em qualquer casa livre
      #   medio:      ganha se puder, bloqueia se precisar; senão, aleatório
      #   impossivel: minimax completo (nunca perde)
      module IA
        module_function

        def jogada(tab, eu, dificuldade, rng)
          livres = Regras.livres(tab)
          case dificuldade
          when :facil then livres[rng.rand(livres.size)]
          when :medio then ganhar_ou_bloquear(tab, eu) || livres[rng.rand(livres.size)]
          else
            melhores = melhores_jogadas(tab, eu)
            melhores[rng.rand(melhores.size)]
          end
        end

        def ganhar_ou_bloquear(tab, eu)
          [eu, Regras::OUTRO[eu]].each do |quem|
            Regras.livres(tab).each do |i|
              teste = tab.dup
              teste[i] = quem
              return i if Regras.vencedor(teste) == quem
            end
          end
          nil
        end

        def melhores_jogadas(tab, eu)
          notas = Regras.livres(tab).to_h do |i|
            teste = tab.dup
            teste[i] = eu
            [i, minimax(teste, Regras::OUTRO[eu], eu)]
          end
          melhor = notas.values.max
          notas.select { |_, v| v == melhor }.keys
        end

        # Só existem ~5.500 posições possíveis: memoriza as notas já calculadas.
        CACHE = {} # rubocop:disable Style/MutableConstant

        # Nota do ponto de vista de `eu`: vitória rápida > vitória lenta > empate > derrota.
        def minimax(tab, vez, eu, profundidade = 1)
          chave = [tab.dup.freeze, vez, eu, profundidade].freeze
          CACHE.fetch(chave) { CACHE[chave] = calcular_minimax(tab, vez, eu, profundidade) }
        end

        def calcular_minimax(tab, vez, eu, profundidade)
          ganhador = Regras.vencedor(tab)
          return 10 - profundidade if ganhador == eu
          return profundidade - 10 if ganhador
          return 0 if tab.none?(&:nil?)

          notas = Regras.livres(tab).map do |i|
            teste = tab.dup
            teste[i] = vez
            minimax(teste, Regras::OUTRO[vez], eu, profundidade + 1)
          end
          vez == eu ? notas.max : notas.min
        end
      end
    end
  end
end
