# frozen_string_literal: true

require 'test_helper'

class BumRegrasTest < Minitest::Test
  R = Arcade::Games::Bum::Regras

  def test_tres_tamanhos
    assert_equal({ largura: 9, altura: 9, minas: 10 }, R::TAMANHOS[:pequeno])
    assert_equal 40, R::TAMANHOS[:medio][:minas]
    assert_equal 99, R::TAMANHOS[:grande][:minas]
  end

  def test_primeira_jogada_sempre_segura_e_abre_area
    R::TAMANHOS.each_key do |tamanho|
      50.times do |seed|
        r = R.new(tamanho: tamanho, rng: Random.new(seed))
        x = seed % r.largura
        y = seed % r.altura
        refute_equal :explodiu, r.abrir(x, y), "#{tamanho} seed #{seed}"
        assert_equal 0, r.numero(x, y), 'a vizinhança também é segura, então a casa é zero'
        total = (0...r.altura).sum { |cy| (0...r.largura).count { |cx| r.mina?(cx, cy) } }
        assert_equal R::TAMANHOS[tamanho][:minas], total
      end
    end
  end

  def test_mesma_seed_mesmo_campo
    a = R.new(rng: Random.new(8))
    b = R.new(rng: Random.new(8))
    a.abrir(4, 4)
    b.abrir(4, 4)
    minas = ->(r) { (0..8).flat_map { |y| (0..8).select { |x| r.mina?(x, y) }.map { |x| [x, y] } } }
    assert_equal minas.call(a), minas.call(b)
  end

  # Campo 5x5 com uma mina no canto (4,4):
  def campo_simples = R.new(largura: 5, altura: 5, minas: 1, rng: Random.new(1)).plantar!([[4, 4]])

  def test_inundacao_abre_todos_os_zeros_e_a_borda_numerada
    r = campo_simples
    assert_equal :venceu, r.abrir(0, 0)
    assert r.aberta?(3, 3)
    assert_equal 1, r.numero(3, 3)
    refute r.aberta?(4, 4)
  end

  def test_bandeira_impede_abrir
    r = campo_simples
    assert r.alternar_bandeira(4, 4)
    assert_equal :ignorada, r.abrir(4, 4)
    assert_equal 0, r.minas_restantes
    assert r.alternar_bandeira(4, 4)
    refute r.bandeira?(4, 4)
  end

  def test_pisar_na_mina_perde
    r = campo_simples
    r.abrir(3, 3)
    assert_equal :explodiu, r.abrir(4, 4)
    assert r.perdeu?
    assert_equal [4, 4], r.explodiu
    assert_equal :ignorada, r.abrir(0, 0)
  end

  def test_abrir_numero_com_bandeiras_certas_abre_vizinhas
    r = R.new(largura: 3, altura: 3, minas: 1, rng: Random.new(1)).plantar!([[0, 0]])
    r.abrir(1, 1)
    assert_equal 1, r.numero(1, 1)
    r.alternar_bandeira(0, 0)
    assert_equal :venceu, r.abrir(1, 1)
  end

  def test_abrir_numero_com_bandeira_errada_explode
    r = R.new(largura: 3, altura: 3, minas: 1, rng: Random.new(1)).plantar!([[0, 0]])
    r.abrir(1, 1)
    r.alternar_bandeira(2, 2)
    assert_equal :explodiu, r.abrir(1, 1)
  end

  def test_premio_por_tempo
    eco = Arcade::Economy
    rapido = eco.premio_bum(:pequeno, 30, venceu: true)
    lento = eco.premio_bum(:pequeno, 300, venceu: true)
    assert_operator rapido[:pontos], :>, lento[:pontos]
    assert_operator rapido[:gems], :>, lento[:gems]
    assert_operator eco.premio_bum(:grande, 300, venceu: true)[:gems], :>, rapido[:gems]
    assert_equal 0, eco.premio_bum(:medio, 10, venceu: false)[:gems]
  end
end

class BumJogoTest < Minitest::Test
  def test_escolhe_tamanho_e_cronometro_so_comeca_na_primeira_jogada
    with_tmpdir do |dir|
      Arcade::Store::Banco.abrir(dir).criar_perfil('Ana')
      ctx = build_ctx(dir)
      app = build_app(ctx)
      app.manager.push(Arcade::UI::Screens::Login.new(ctx))
      press(app, :enter)
      press(app, :enter)
      5.times { press(app, :down) }
      press(app, :enter) # Bum! é o 6º jogo
      assert_includes screen(app), 'Escolha o tamanho do campo'
      press(app, :down, :enter) # médio
      jogo = app.manager.current.game
      assert_equal :medio, jogo.tamanho
      press(app, ticks: 120)
      assert_equal 0, jogo.segundos
      press(app, :enter)
      press(app, ticks: 120)
      assert_equal 2, jogo.segundos
      assert_includes screen(app), 'tempo: 2s'
    end
  end
end
