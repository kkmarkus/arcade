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

    # --- Jogo da Velha ------------------------------------------------------
    # Gems e pontos contra a IA, por dificuldade. Contra o "impossível" só dá para empatar.
    VELHA = {
      vitoria: { facil: 8, medio: 25, impossivel: 0 }.freeze,
      empate: { facil: 2, medio: 8, impossivel: 20 }.freeze,
      pontos: { facil: 1, medio: 3, impossivel: 5 }.freeze
    }.freeze

    # --- Bum! (minas) -------------------------------------------------------
    # Vitória paga a base do tamanho; terminar abaixo do tempo de referência paga +50%.
    # Pontos de ranking caem com o tempo: base * 100 / (segundos + 10).
    BUM = {
      gems: { pequeno: 15, medio: 40, grande: 90 }.freeze,
      tempo_ref: { pequeno: 60, medio: 240, grande: 600 }.freeze,
      pontos_base: { pequeno: 1_000, medio: 4_000, grande: 10_000 }.freeze
    }.freeze

    # --- Forca --------------------------------------------------------------
    FORCA = { erros_max: 6, gems_base: 8, gems_por_vida: 3, pontos_por_vida: 100, pontos_por_letra: 10 }.freeze

    # --- Par Perfeito (4x4) -------------------------------------------------
    # 1 gem a cada 100 pontos; a peça-alvo conta como vitória.
    PAR_PERFEITO = { pontos_por_gem: 100, peca_alvo: 2048, chance_quatro: Rational(1, 10) }.freeze

    # === Jogos de aposta ====================================================
    # O jogador paga a aposta antes (Banco#apostar!) e recebe o RETORNO bruto no fim.
    # RTP = retorno médio / aposta. Provado em test/economy/rtp_test.rb (1.000.000 de rodadas).

    # --- Caça-Níquel --------------------------------------------------------
    APOSTAS_CACA_NIQUEL = [10, 50, 100].freeze

    # Os três rolos usam a mesma faixa com estes pesos (soma 27).
    SIMBOLOS_CACA_NIQUEL = [
      { id: :cereja, emoji: '🍒', peso: 7 },
      { id: :limao, emoji: '🍋', peso: 6 },
      { id: :uva, emoji: '🍇', peso: 5 },
      { id: :sino, emoji: '🔔', peso: 4 },
      { id: :estrela, emoji: '⭐', peso: 3 },
      { id: :diamante, emoji: '💎', peso: 2 }
    ].freeze

    # Tabela de pagamentos (multiplicador da aposta). A tela mostra exatamente esta lista.
    # A primeira regra que casar vale. RTP exato = 6230/6561 ≈ 94,96%.
    PAGAMENTOS_CACA_NIQUEL = [
      { tipo: :tres, simbolo: :diamante, mult: 80 },
      { tipo: :tres, simbolo: :estrela, mult: 40 },
      { tipo: :tres, simbolo: :sino, mult: 30 },
      { tipo: :tres, simbolo: :uva, mult: 20 },
      { tipo: :tres, simbolo: :limao, mult: 15 },
      { tipo: :tres, simbolo: :cereja, mult: 10 },
      { tipo: :duas, simbolo: :cereja, mult: 2 }
    ].freeze

    # --- Vinte e Um ---------------------------------------------------------
    APOSTAS_VINTE_E_UM = [10, 50, 100].freeze
    VINTE_E_UM = {
      # retorno bruto em múltiplos da aposta
      retorno: { blackjack: Rational(21, 10), vitoria: 2, empate: 1, derrota: 0 }.freeze, # blackjack paga 11:10
      dealer_para_em: 17, # dealer para em qualquer 17 (inclusive com Ás valendo 11)
      # Double or Nothing: depois de ganhar, arrisca o retorno inteiro numa chance de dobrar.
      dobro_ou_nada_chance: Rational(12, 25) # 48%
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

    def premio_velha(desfecho, dificuldade)
      return { gems: 0, pontos: 0, vitoria: false } if desfecho == :derrota

      tabela = desfecho == :vitoria ? VELHA[:vitoria] : VELHA[:empate]
      pontos = desfecho == :vitoria ? VELHA[:pontos].fetch(dificuldade) * 2 : VELHA[:pontos].fetch(dificuldade)
      { gems: tabela.fetch(dificuldade), pontos: pontos, vitoria: desfecho == :vitoria }
    end

    def premio_bum(tamanho, segundos, venceu:)
      return { gems: 0, pontos: 0, vitoria: false } unless venceu

      base = BUM[:gems].fetch(tamanho)
      gems = segundos <= BUM[:tempo_ref].fetch(tamanho) ? base + (base / 2) : base
      { gems: gems, pontos: BUM[:pontos_base].fetch(tamanho) * 100 / (segundos.to_i + 10), vitoria: true }
    end

    def premio_forca(erros:, letras:, venceu:)
      return { gems: 0, pontos: 0, vitoria: false } unless venceu

      vidas = FORCA[:erros_max] - erros
      { gems: FORCA[:gems_base] + (vidas * FORCA[:gems_por_vida]),
        pontos: (vidas * FORCA[:pontos_por_vida]) + (letras * FORCA[:pontos_por_letra]), vitoria: true }
    end

    def premio_par_perfeito(pontuacao, maior_peca)
      { gems: pontuacao / PAR_PERFEITO[:pontos_por_gem], pontos: pontuacao,
        vitoria: maior_peca >= PAR_PERFEITO[:peca_alvo] }
    end

    # Sorteia os três símbolos do Caça-Níquel pelos pesos.
    def caca_niquel_sortear(rng)
      total = SIMBOLOS_CACA_NIQUEL.sum { |s| s[:peso] }
      Array.new(3) do
        n = rng.rand(total)
        SIMBOLOS_CACA_NIQUEL.find { |s| (n -= s[:peso]).negative? }[:id]
      end
    end

    # Regra da tabela que casa com os rolos (ou nil).
    def caca_niquel_regra(rolos)
      PAGAMENTOS_CACA_NIQUEL.find do |r|
        case r[:tipo]
        when :tres then rolos.all?(r[:simbolo])
        when :duas then rolos.count(r[:simbolo]) == 2
        end
      end
    end

    def caca_niquel_retorno(rolos, aposta)
      regra = caca_niquel_regra(rolos)
      regra ? aposta * regra[:mult] : 0
    end

    # RTP exato por enumeração de todas as combinações ponderadas.
    def caca_niquel_rtp_exato
      total = SIMBOLOS_CACA_NIQUEL.sum { |s| s[:peso] }
      SIMBOLOS_CACA_NIQUEL.repeated_permutation(3).sum do |combo|
        prob = combo.map { |s| Rational(s[:peso], total) }.reduce(:*)
        regra = caca_niquel_regra(combo.map { |s| s[:id] })
        regra ? prob * regra[:mult] : 0
      end
    end

    def vinte_e_um_retorno(desfecho, aposta)
      (VINTE_E_UM[:retorno].fetch(desfecho) * aposta).floor
    end

    # Double or Nothing: devolve [ganhou?, novo_retorno].
    def dobro_ou_nada(retorno, rng)
      chance = VINTE_E_UM[:dobro_ou_nada_chance]
      ganhou = rng.rand < chance
      [ganhou, ganhou ? retorno * 2 : 0]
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
        # Apostas: `gems` é o retorno bruto calculado pelas regras acima (a aposta já foi
        # descontada em Banco#apostar!). Sem streak e sem limite, para não alterar o RTP.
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
