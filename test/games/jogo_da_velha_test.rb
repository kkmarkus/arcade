# frozen_string_literal: true

require 'test_helper'

class JogoDaVelhaRegrasTest < Minitest::Test
  R = Arcade::Games::JogoDaVelha::Regras
  IA = Arcade::Games::JogoDaVelha::IA

  def tab(str) = str.chars.map { |c| { 'X' => :x, 'O' => :o }[c] }

  def test_casas_a1_ate_c3
    assert_equal 0, R.casa('A1')
    assert_equal 4, R.casa('b2')
    assert_equal 8, R.casa('C3')
    assert_nil R.casa('D1')
    assert_nil R.casa('A4')
    assert_equal 'B3', R.nome_casa(5)
  end

  def test_vencedor_linhas_colunas_diagonais
    assert_equal :x, R.vencedor(tab('XXX......'))
    assert_equal :o, R.vencedor(tab('O..O..O..'))
    assert_equal :x, R.vencedor(tab('..X.X.X..'))
    assert_nil R.vencedor(tab('XOXXOOOXX'))
  end

  def test_jogadas_alternam_e_casa_ocupada_e_recusada
    r = R.new
    assert r.jogar!(4)
    assert_equal :o, r.vez
    refute r.jogar!(4)
    refute r.jogar!(9)
    assert_equal :o, r.vez
  end

  def test_empate_e_fim
    r = R.new(tabuleiro: tab('XOXXOOOX.'), vez: :x)
    r.jogar!(8)
    assert r.empate?
    assert r.encerrado?
    refute r.jogar!(0)
  end

  def test_medio_ganha_quando_pode_e_bloqueia_quando_precisa
    assert_equal 2, IA.jogada(tab('OO.XX....'), :o, :medio, Random.new(1)), 'prefere ganhar'
    assert_equal 5, IA.jogada(tab('O..XX....'), :o, :medio, Random.new(1)), 'bloqueia'
  end

  def test_facil_joga_em_casa_livre_e_e_deterministico_com_seed
    t = tab('XO.......')
    a = IA.jogada(t, :o, :facil, Random.new(9))
    assert_nil t[a]
    assert_equal a, IA.jogada(t, :o, :facil, Random.new(9))
  end

  def test_impossivel_nunca_perde_para_jogador_aleatorio
    rng = Random.new(2026)
    400.times do |n|
      r = R.new
      ia = n.even? ? :o : :x # alterna quem começa
      until r.encerrado?
        casa = r.vez == ia ? IA.jogada(r.tabuleiro, ia, :impossivel, rng) : r.livres.sample(random: rng)
        r.jogar!(casa)
      end
      refute_equal R::OUTRO[ia], r.vencedor, "IA perdeu na partida #{n}: #{r.tabuleiro.inspect}"
    end
  end

  def test_impossivel_contra_impossivel_empata
    rng = Random.new(1)
    r = R.new
    r.jogar!(IA.jogada(r.tabuleiro, r.vez, :impossivel, rng)) until r.encerrado?
    assert r.empate?
  end

  def test_premios_da_economy
    eco = Arcade::Economy
    assert_equal eco::VELHA[:vitoria][:medio], eco.premio_velha(:vitoria, :medio)[:gems]
    assert_equal eco::VELHA[:empate][:impossivel], eco.premio_velha(:empate, :impossivel)[:gems]
    assert_equal 0, eco.premio_velha(:derrota, :facil)[:gems]
  end
end

class JogoDaVelhaTelaTest < Minitest::Test
  def entrar(dir)
    Arcade::Store::Banco.abrir(dir).criar_perfil('Ana')
    ctx = build_ctx(dir)
    app = build_app(ctx)
    app.manager.push(Arcade::UI::Screens::Login.new(ctx))
    press(app, :enter)
    press(app, :enter)
    press(app, :down, :down, :enter) # 3º jogo: Jogo da Velha
    [ctx, app]
  end

  def test_escolhe_modo_e_dificuldade_e_vence_o_facil
    with_tmpdir do |dir|
      _ctx, app = entrar(dir)
      assert_includes screen(app), 'Como você quer jogar?'
      press(app, :enter) # contra o computador
      assert_includes screen(app), 'Escolha a dificuldade'
      press(app, :enter) # fácil
      jogo = app.manager.current.game
      assert_equal :facil, jogo.dificuldade
      assert_includes screen(app), 'contra o computador (Fácil)'

      # Joga digitando casas até acabar (a IA fácil é aleatória; seed fixa no ctx).
      %w[B2 A1 A3 C1 C3 A2 B1 B3 C2].each do |casa|
        break if jogo.regras.encerrado?

        press(app, casa.downcase) if jogo.regras.vez == :x
        press(app, ticks: 30)
      end
      assert jogo.regras.encerrado?
      press(app, :enter) # continuar
      press(app, :enter, ticks: 60)
      assert_match(/Vitória|Fim de jogo/, screen(app))
      stats = Arcade::Store::Banco.abrir(dir).perfil('ana').stats(:jogo_da_velha)
      assert_equal 1, stats['partidas']
    end
  end

  def test_dois_jogadores_nao_entra_no_ranking
    with_tmpdir do |dir|
      ctx, app = entrar(dir)
      press(app, :down, :enter) # 2 jogadores
      jogo = app.manager.current.game
      assert_equal :dois_jogadores, jogo.modo
      %w[a1 b1 a2 b2 a3].each { |c| press(app, c) } # X vence na linha A
      assert_includes screen(app), 'O jogador X venceu!'
      press(app, :enter)
      press(app, :enter, ticks: 60)
      assert_includes screen(app), 'Modo 2 jogadores não vale gems nem ranking.'
      assert_empty ctx.banco.ranking(:jogo_da_velha)
    end
  end
end
