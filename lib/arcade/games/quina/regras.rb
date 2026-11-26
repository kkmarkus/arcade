# frozen_string_literal: true

require_relative '../palavras'

module Arcade
  module Games
    module Quina
      # Lógica pura do Quina: adivinhar uma palavra de 5 letras em 6 tentativas.
      class Regras
        TAMANHO = 5
        TENTATIVAS = 6
        PRIORIDADE = { ausente: 0, presente: 1, certa: 2 }.freeze

        Tentativa = Data.define(:palavra, :avaliacao)

        attr_reader :resposta, :tentativas

        # Avaliação em duas passagens, correta para letras repetidas:
        # 1) marca as letras na posição certa e as tira da contagem;
        # 2) marca "presente" só enquanto ainda houver aquela letra sobrando.
        def self.avaliar(chute, resposta)
          chute = chute.chars
          alvo = resposta.chars
          resultado = Array.new(chute.size, :ausente)
          sobra = Hash.new(0)
          chute.each_with_index do |letra, i|
            if letra == alvo[i]
              resultado[i] = :certa
            else
              sobra[alvo[i]] += 1
            end
          end
          # Segunda passagem obrigatoriamente separada: depende da contagem completa da primeira.
          chute.each_with_index do |letra, i| # rubocop:disable Style/CombinableLoops
            next if resultado[i] == :certa || sobra[letra].zero?

            resultado[i] = :presente
            sobra[letra] -= 1
          end
          resultado
        end

        def initialize(rng:, palavras: Palavras.padrao, resposta: nil)
          @palavras = palavras
          entrada = resposta ? palavras.buscar(resposta) : palavras.sortear(rng, tamanho: TAMANHO)
          raise ArgumentError, "resposta fora do dicionário: #{resposta}" unless entrada

          @entrada = entrada
          @resposta = entrada.normal
          @tentativas = []
        end

        # Palavra com acentos, para mostrar no fim.
        def resposta_exibicao = @entrada.palavra.upcase

        # Retorna :ok, :tamanho, :desconhecida ou :encerrado. Tentativa inválida não gasta chance.
        def chutar(texto)
          return :encerrado if encerrado?

          normal = Palavras.normalizar(texto)
          return :tamanho unless normal.length == TAMANHO
          return :desconhecida unless @palavras.existe?(normal)

          @tentativas << Tentativa.new(palavra: normal, avaliacao: self.class.avaliar(normal, @resposta))
          :ok
        end

        def acertou? = @tentativas.last&.palavra == @resposta
        def encerrado? = acertou? || @tentativas.size >= TENTATIVAS
        def restantes = TENTATIVAS - @tentativas.size

        # Melhor informação conhecida de cada letra (certa > presente > ausente).
        # `ate` limita às primeiras N tentativas (usado durante a revelação).
        def teclado(ate: @tentativas.size)
          estado = {}
          @tentativas.first(ate).each do |t|
            t.palavra.chars.zip(t.avaliacao).each do |letra, av|
              estado[letra] = av if estado[letra].nil? || PRIORIDADE[av] > PRIORIDADE[estado[letra]]
            end
          end
          estado
        end
      end
    end
  end
end
