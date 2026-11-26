# frozen_string_literal: true

require 'test_helper'

class CobrinhaRegrasTest < Minitest::Test
  Regras = Arcade::Games::Cobrinha::Regras

  def nova(**)
    Regras.new(largura: 10, altura: 8, rng: Random.new(1), **)
  end

  def test_anda_na_direcao_atual
    r = nova(corpo: [[5, 4], [4, 4], [3, 4]])
    r.instance_variable_set(:@comida, [0, 0])
    assert_equal :moveu, r.passo
    assert_equal [[6, 4], [5, 4], [4, 4]], r.corpo
  end

  def test_meia_volta_e_repeticao_sao_ignoradas
    r = nova
    refute r.virar(:left), 'meia-volta'
    refute r.virar(:right), 'mesma direção'
    assert r.virar(:up)
    refute r.virar(:down), 'meia-volta em relação à última virada na fila'
  end

  def test_fila_de_teclas_aplica_uma_virada_por_passo
    r = nova(corpo: [[5, 4], [4, 4], [3, 4]])
    r.instance_variable_set(:@comida, [0, 0])
    assert r.virar(:up)
    assert r.virar(:left)
    r.passo
    assert_equal [5, 3], r.cabeca
    r.passo
    assert_equal [4, 3], r.cabeca
    assert_empty r.fila
  end

  def test_fila_tem_limite
    r = nova
    assert r.virar(:up)
    assert r.virar(:left)
    assert r.virar(:down)
    refute r.virar(:right)
  end

  def test_comer_cresce_e_pontua_e_comida_nunca_nasce_na_cobra
    r = nova(corpo: [[5, 4], [4, 4], [3, 4]])
    r.instance_variable_set(:@comida, [6, 4])
    assert_equal :comeu, r.passo
    assert_equal 4, r.corpo.size
    assert_equal 1, r.macas
    refute_includes r.corpo, r.comida
  end

  def test_bater_na_parede_mata
    r = nova(corpo: [[9, 4], [8, 4], [7, 4]])
    r.instance_variable_set(:@comida, [0, 0])
    assert_equal :morreu, r.passo
    refute r.viva?
  end

  def test_bater_no_proprio_corpo_mata
    # Cabeça em (5,4) indo para baixo, corpo em U: (5,5) é corpo e não é o rabo.
    r = nova(corpo: [[5, 4], [6, 4], [6, 5], [5, 5], [4, 5]], direcao: :down)
    r.instance_variable_set(:@comida, [0, 0])
    assert_equal :morreu, r.passo
  end

  def test_entrar_na_casa_que_o_rabo_esta_deixando_nao_mata
    # Quadrado 2x2: a cabeça vai para onde o rabo está agora.
    r = nova(corpo: [[5, 4], [6, 4], [6, 5], [5, 5]], direcao: :down)
    r.instance_variable_set(:@comida, [0, 0])
    assert_equal :moveu, r.passo
    assert_equal [5, 5], r.cabeca
    assert r.viva?
  end

  def test_rabo_nao_libera_a_casa_quando_a_cobra_cresce
    r = nova(corpo: [[5, 4], [6, 4], [6, 5], [5, 5]], direcao: :down)
    r.instance_variable_set(:@comida, [5, 5])
    assert_equal :morreu, r.passo
  end

  def test_velocidade_aumenta_com_a_pontuacao
    r = nova(velocidade: 'normal')
    inicial = r.ticks_por_passo
    r.instance_variable_set(:@macas, Regras::ACELERA_A_CADA * 2)
    assert_equal inicial - 2, r.ticks_por_passo
    r.instance_variable_set(:@macas, 999)
    assert_equal Regras::TICKS_MINIMO, r.ticks_por_passo
    assert_operator nova(velocidade: 'lenta').ticks_por_passo, :>, nova(velocidade: 'rapida').ticks_por_passo
  end

  def test_mesma_seed_mesma_partida
    a = nova
    b = nova
    assert_equal a.comida, b.comida
  end

  def test_grade_se_adapta_ao_terminal
    jogo = Arcade::Games::Cobrinha::Jogo
    assert_equal [38, 18], jogo.grade_para([80, 24])
    assert_equal [40, 22], jogo.grade_para([200, 60])
  end
end

class CobrinhaJogoTest < Minitest::Test
  def test_partida_ate_bater_e_resultado
    with_tmpdir do |dir|
      ctx = build_ctx(dir)
      ctx.perfil = ctx.banco.criar_perfil('Ana')
      jogo = Arcade::Games::Cobrinha::Jogo.new(ctx: ctx, rng: Random.new(3))
      canvas = Arcade::UI::Canvas.new(80, 24)
      jogo.render(canvas)
      assert_includes canvas.plain_lines.join, '██'
      2000.times do
        jogo.update([])
        break if jogo.finished?
      end
      assert jogo.finished?, 'indo reto, a cobra bate na parede'
      assert_equal({ gems: 0, pontos: 0, stats: { vitoria: false, extras: { 'macas' => 0 } } }, jogo.result) if
        jogo.regras.macas.zero?
    end
  end

  def test_pausa_congela_o_jogo
    with_tmpdir do |dir|
      ctx = build_ctx(dir)
      jogo = Arcade::Games::Cobrinha::Jogo.new(ctx: ctx, rng: Random.new(3))
      jogo.update(keys('p'))
      cabeca = jogo.regras.cabeca
      100.times { jogo.update([]) }
      assert_equal cabeca, jogo.regras.cabeca
      jogo.update(keys('P'))
      100.times { jogo.update([]) }
      refute_equal cabeca, jogo.regras.cabeca
    end
  end

  def test_premio_vem_da_economy
    premio = Arcade::Economy.premio_cobrinha(12)
    assert_equal 12 * Arcade::Economy::COBRINHA[:gems_por_ponto], premio[:gems]
    assert premio[:vitoria]
    refute Arcade::Economy.premio_cobrinha(Arcade::Economy::COBRINHA[:meta_vitoria] - 1)[:vitoria]
  end
end
