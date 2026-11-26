# frozen_string_literal: true

module Arcade
  # TODAS as regras de prêmio, chances e multiplicadores do arcade ficam aqui.
  # As telas de pagamento leem destas mesmas constantes; os jogos pedem o cálculo
  # para este módulo e a recompensa é calculada UMA vez (Recompensa é imutável).
  module Economy
    GEMS_INICIAIS = 200
    BONUS_DIARIO = 100

    # Multiplicador por vitórias seguidas em jogos de habilidade:
    # 1ª vitória x1, 2ª x1.25, 3ª x1.5, 4ª x1.75, 5ª em diante x2.
    STREAK_MULTIPLICADORES = [1.0, 1.25, 1.5, 1.75, 2.0].freeze

    # Teto de gems ganhas por dia somando todos os jogos de habilidade.
    LIMITE_DIARIO_HABILIDADE = 600

    # --- Cobrinha (Snake) ---------------------------------------------------
    # Gems por maçã comida; a partida conta como vitória a partir da meta.
    COBRINHA = { gems_por_ponto: 2, meta_vitoria: 10 }.freeze

    # --- Quina (palavra de 5 letras) -----------------------------------------------
    # Prêmio e pontos de ranking pelo número de tentativas usadas para acertar.
    QUINA = {
      gems: { 1 => 80, 2 => 60, 3 => 45, 4 => 35, 5 => 25, 6 => 15 }.freeze,
      pontos: { 1 => 600, 2 => 500, 3 => 400, 4 => 300, 5 => 200, 6 => 100 }.freeze
    }.freeze

    # Resultado final de uma partida/aposta, já com streak e limite aplicados.
    Recompensa = Data.define(
      :jogo, :modo, :tipo, :pontos, :vitoria, :gems_base, :multiplicador, :gems,
      :limitado, :streak, :stats
    ) do
      def ganhou_gems? = gems.positive?
    end

    module_function

    def premio_cobrinha(macas)
      { gems: macas * COBRINHA[:gems_por_ponto], pontos: macas, vitoria: macas >= COBRINHA[:meta_vitoria] }
    end

    # tentativas: 1..6 quando acertou, nil quando não acertou.
    def premio_quina(tentativas)
      return { gems: 0, pontos: 0, vitoria: false } if tentativas.nil?

      { gems: QUINA[:gems].fetch(tentativas), pontos: QUINA[:pontos].fetch(tentativas), vitoria: true }
    end

    def multiplicador_streak(streak)
      return 1.0 if streak <= 0

      STREAK_MULTIPLICADORES[[streak, STREAK_MULTIPLICADORES.size].min - 1]
    end

    # Calcula a recompensa de uma partida. Não altera nada: o Banco aplica o resultado.
    #
    #   info:      metadados do jogo (Game.info)
    #   resultado: { gems:, pontos:, stats: } devolvido pelo jogo
    #   streak:    vitórias seguidas do perfil antes desta partida
    #   ganho_hoje: gems de habilidade já ganhas hoje
    def liquidar(info:, resultado:, modo:, streak:, ganho_hoje:)
      stats = resultado[:stats] || {}
      pontos = resultado[:pontos].to_i
      vitoria = stats[:vitoria] ? true : false
      base = resultado[:gems].to_i

      if info[:tipo] == :aposta
        # Apostas: o valor já vem líquido do cálculo do próprio jogo (ver regras abaixo);
        # sem streak e sem limite, para não alterar o retorno esperado.
        return Recompensa.new(jogo: info[:id], modo: modo, tipo: :aposta, pontos: pontos, vitoria: vitoria,
                              gems_base: base, multiplicador: 1.0, gems: base, limitado: false,
                              streak: streak, stats: stats)
      end

      if modo.to_s == 'dois_jogadores'
        # Modo 2 jogadores: diversão local, não vale gems nem ranking nem streak.
        return Recompensa.new(jogo: info[:id], modo: modo, tipo: :habilidade, pontos: pontos, vitoria: vitoria,
                              gems_base: 0, multiplicador: 1.0, gems: 0, limitado: false,
                              streak: streak, stats: stats)
      end

      novo_streak = vitoria ? streak + 1 : 0
      mult = vitoria ? multiplicador_streak(novo_streak) : 1.0
      bruto = (base * mult).floor
      restante = [LIMITE_DIARIO_HABILIDADE - ganho_hoje, 0].max
      gems = bruto.clamp(0, restante)
      Recompensa.new(jogo: info[:id], modo: modo, tipo: :habilidade, pontos: pontos, vitoria: vitoria,
                     gems_base: base, multiplicador: mult, gems: gems, limitado: gems < bruto,
                     streak: novo_streak, stats: stats)
    end
  end
end
