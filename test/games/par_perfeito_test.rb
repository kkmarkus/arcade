# frozen_string_literal: true

require 'test_helper'

class ParPerfeitoRegrasTest < Minitest::Test
  R = Arcade::Games::ParPerfeito::Regras

  def linha(valores) = R.deslizar_linha(valores)

  def test_quatro_iguais_viram_dois_pares
    assert_equal [[4, 4, 0, 0], 8], linha([2, 2, 2, 2])
  end

  def test_cada_peca_junta_uma_vez_por_movimento
    assert_equal [[8, 8, 0, 0], 8], linha([4, 4, 8, 0])
    assert_equal [[4, 8, 0, 0], 12], linha([2, 2, 4, 4])
  end

  def test_desliza_por_cima_de_espacos
    assert_equal [[4, 2, 0, 0], 4], linha([2, 0, 2, 2])
    assert_equal [[2, 0, 0, 0], 0], linha([0, 0, 0, 2])
    assert_equal [[2, 4, 2, 4], 0], linha([2, 4, 2, 4])
  end

  def tabuleiro(*linhas) = R.new(rng: Random.new(1), tabuleiro: linhas)

  def test_direcoes
    t = [[2, 0, 0, 2], [0, 0, 0, 0], [0, 0, 0, 0], [2, 0, 0, 0]]
    r = tabuleiro(*t)
    assert r.mover(:right)
    assert_equal 4, r.tabuleiro[0][3]
    assert_equal 2, r.tabuleiro[3][3]

    r = tabuleiro(*t)
    assert r.mover(:down)
    assert_equal 4, r.tabuleiro[3][0]
    assert_equal 2, r.tabuleiro[3][3]

    r = tabuleiro(*t)
    assert r.mover(:up)
    assert_equal 4, r.tabuleiro[0][0]
    assert_equal 4, r.pontuacao
  end

  def test_movimento_sem_efeito_nao_cria_peca
    r = tabuleiro([2, 4, 2, 4], [4, 2, 4, 2], [2, 4, 2, 4], [4, 2, 4, 2])
    refute r.mover(:left)
    refute r.pode_mover?
    assert r.encerrado?
  end

  def test_movimento_valido_cria_uma_peca_nova
    r = tabuleiro([2, 2, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0])
    r.mover(:left)
    assert_equal 2, r.tabuleiro.flatten.count(&:positive?)
    assert(r.tabuleiro.flatten.all? { |v| [0, 2, 4].include?(v) })
  end

  def test_tabuleiro_cheio_mas_com_par_ainda_pode_mover
    r = tabuleiro([2, 2, 4, 8], [4, 8, 2, 4], [8, 4, 8, 2], [2, 8, 4, 8])
    assert r.pode_mover?
  end

  def test_inicio_tem_duas_pecas_e_seed_e_deterministica
    a = R.new(rng: Random.new(42))
    b = R.new(rng: Random.new(42))
    assert_equal 2, a.tabuleiro.flatten.count(&:positive?)
    assert_equal a.tabuleiro, b.tabuleiro
  end

  def test_premio_pela_pontuacao
    eco = Arcade::Economy
    assert_equal({ gems: 25, pontos: 2_500, vitoria: false }, eco.premio_par_perfeito(2_500, 256))
    assert eco.premio_par_perfeito(30_000, 2048)[:vitoria]
  end
end

class ParPerfeitoJogoTest < Minitest::Test
  def test_sair_no_meio_guarda_a_pontuacao_no_ranking
    with_tmpdir do |dir|
      Arcade::Store::Banco.abrir(dir).criar_perfil('Ana')
      ctx = build_ctx(dir)
      app = build_app(ctx)
      app.manager.push(Arcade::UI::Screens::Login.new(ctx))
      press(app, :enter)
      press(app, :enter)
      7.times { press(app, :down) }
      press(app, :enter) # Par Perfeito é o 8º jogo
      jogo = app.manager.current.game
      assert_kind_of Arcade::Games::ParPerfeito::Jogo, jogo
      40.times { |i| press(app, %i[left up right down][i % 4]) }
      pontos = jogo.regras.pontuacao
      assert_operator pontos, :>, 0
      press(app, :esc)
      assert_includes screen(app), "(#{pontos}) será registrada"
      press(app, :down, :enter)
      press(app, :enter, ticks: 60)
      assert_equal pontos, ctx.banco.ranking(:par_perfeito).first['pontos']
    end
  end
end
