# frozen_string_literal: true

require_relative '../../economy'

module Arcade
  module Games
    module VinteEUm
      NAIPES = %w[♠ ♥ ♦ ♣].freeze
      VALORES = %w[A 2 3 4 5 6 7 8 9 10 J Q K].freeze

      Carta = Data.define(:valor, :naipe) do
        def pontos
          case valor
          when 'A' then 1
          when 'J', 'Q', 'K' then 10
          else valor.to_i
          end
        end

        def vermelha? = %w[♥ ♦].include?(naipe)
        def to_s = "#{valor}#{naipe}"
      end

      # Baralho real de 52 cartas, embaralhado com o rng injetado (Fisher-Yates do Ruby).
      class Baralho
        def self.completo = NAIPES.product(VALORES).map { |n, v| Carta.new(valor: v, naipe: n) }

        def initialize(rng)
          @cartas = self.class.completo.shuffle(random: rng)
        end

        def comprar = @cartas.pop
        def restantes = @cartas.size
      end

      # Mão: o Ás vale 11 quando não estoura, senão vale 1.
      class Mao
        attr_reader :cartas

        def initialize(cartas = []) = @cartas = cartas.dup

        def <<(carta)
          @cartas << carta
          self
        end

        def total
          soma = @cartas.sum(&:pontos)
          macia? ? soma + 10 : soma
        end

        # "Mão macia": tem um Ás que pode valer 11 sem estourar.
        def macia? = @cartas.any? { |c| c.valor == 'A' } && @cartas.sum(&:pontos) + 10 <= 21

        def estourou? = total > 21
        def blackjack? = @cartas.size == 2 && total == 21
      end

      # Uma rodada: dá as cartas, aceita pedir/parar, joga o dealer e define o desfecho.
      class Rodada
        attr_reader :jogador, :dealer, :aposta, :desfecho

        # `baralho:` permite injetar a ordem das cartas nos testes (recebe #comprar).
        # Ordem da distribuição: jogador, dealer, jogador, dealer.
        def initialize(aposta:, rng:, baralho: nil)
          @aposta = aposta
          @baralho = baralho || Baralho.new(rng)
          @jogador = Mao.new
          @dealer = Mao.new
          2.times do
            @jogador << @baralho.comprar
            @dealer << @baralho.comprar
          end
          @desfecho = nil
          checar_naturais
        end

        def encerrada? = !@desfecho.nil?

        def pedir!
          return if encerrada?

          @jogador << @baralho.comprar
          if @jogador.estourou?
            @desfecho = :derrota
          elsif @jogador.total == 21
            parar!
          end
        end

        def parar!
          return if encerrada?

          @dealer << @baralho.comprar while @dealer.total < Economy::VINTE_E_UM[:dealer_para_em]
          @desfecho = comparar
        end

        def retorno = encerrada? ? Economy.vinte_e_um_retorno(@desfecho, @aposta) : 0

        private

        def checar_naturais
          return unless @jogador.blackjack? || @dealer.blackjack?

          @desfecho = if @jogador.blackjack? && @dealer.blackjack? then :empate
                      elsif @jogador.blackjack? then :blackjack
                      else :derrota
                      end
        end

        def comparar
          j = @jogador.total
          d = @dealer.total
          return :vitoria if @dealer.estourou? || j > d
          return :empate if j == d

          :derrota
        end
      end

      # Estratégia básica para quem só pode pedir ou parar (dealer para no 17).
      # Usada no teste de RTP como referência do melhor jogo possível.
      module Estrategia
        module_function

        def basica(mao, carta_dealer)
          d = carta_dealer.valor == 'A' ? 11 : carta_dealer.pontos
          t = mao.total
          if mao.macia?
            return :parar if t >= 19
            return d.between?(2, 8) ? :parar : :pedir if t == 18

            return :pedir
          end
          return :parar if t >= 17
          return d.between?(2, 6) ? :parar : :pedir if t >= 13
          return d.between?(4, 6) ? :parar : :pedir if t == 12

          :pedir
        end

        # Estratégia ingênua: imita o dealer (pede até 17).
        def imitar_dealer(mao, _carta_dealer) = mao.total < 17 ? :pedir : :parar
      end
    end
  end
end
