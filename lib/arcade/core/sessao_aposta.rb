# frozen_string_literal: true

module Arcade
  module Core
    # Sessão de um jogo de aposta: cada rodada desconta a aposta e grava na hora,
    # e o retorno é liquidado (e gravado) uma única vez no fim da rodada.
    # Assim fechar o programa no meio não devolve a aposta nem paga duas vezes.
    class SessaoAposta
      attr_reader :rodadas, :apostado, :retornado, :ultima

      def initialize(ctx, info)
        @ctx = ctx
        @info = info
        @rodadas = 0
        @apostado = 0
        @retornado = 0
        @ultima = nil
      end

      def saldo = @ctx.perfil_atual.gems
      def pode_apostar?(valor) = saldo >= valor
      def liquido = @retornado - @apostado

      def apostar!(valor)
        @ctx.banco.apostar!(@ctx.perfil_atual, valor)
        @apostado += valor
      end

      # Grava o retorno bruto da rodada e devolve a Recompensa (para a tela só exibir).
      def liquidar(aposta:, retorno:, stats: {})
        lucro = retorno - aposta
        resultado = { gems: retorno, pontos: [lucro, 0].max,
                      stats: stats.merge(vitoria: lucro.positive?, aposta: aposta) }
        @ultima = @ctx.banco.registrar_partida(@ctx.perfil_atual, @info, resultado)
        @rodadas += 1
        @retornado += retorno
        @ultima
      end
    end
  end
end
