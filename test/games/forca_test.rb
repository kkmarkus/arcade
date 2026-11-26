# frozen_string_literal: true

require 'test_helper'

class ForcaRegrasTest < Minitest::Test
  R = Arcade::Games::Forca::Regras
  D = Arcade::Games::Forca::Desenho

  def test_acerto_erro_e_repetida
    r = R.new(rng: Random.new(1), palavra: 'banana')
    assert_equal :acertou, r.chutar('a')
    assert_equal :repetida, r.chutar('A')
    assert_equal :errou, r.chutar('z')
    assert_equal :repetida, r.chutar('z')
    assert_equal 1, r.erros, 'letra repetida não conta erro de novo'
    assert_equal :invalida, r.chutar('1')
    assert_equal %w[_ A _ A _ A], r.mascara
  end

  def test_acentos_sao_ignorados_e_aparecem_na_palavra
    r = R.new(rng: Random.new(1), palavra: 'maracujá')
    r.chutar('á')
    assert_equal %w[_ A _ A _ _ _ Á], r.mascara
    %w[m r c u j].each { |l| r.chutar(l) }
    assert r.venceu?
  end

  def test_seis_erros_perdem
    r = R.new(rng: Random.new(1), palavra: 'banana')
    %w[q w e r t y].each { |l| assert_equal :errou, r.chutar(l) }
    assert r.perdeu?
    assert_equal :encerrado, r.chutar('b')
    assert_equal %w[B A N A N A], r.mascara(revelar: true)
  end

  def test_categoria_e_dica_e_sorteio_respeita_tamanho
    100.times do |seed|
      r = R.new(rng: Random.new(seed))
      refute_equal '-', r.categoria
      assert r.resposta.length.between?(R::TAMANHO_MIN, R::TAMANHO_MAX)
    end
    assert_equal 'fruta', R.new(rng: Random.new(1), palavra: 'banana').categoria
  end

  def test_desenho_tem_sete_estagios_que_crescem
    estagios = (0..6).map { |n| D.linhas(n).join("\n") }
    assert_equal 7, estagios.uniq.size
    estagios.each_cons(2) { |a, b| assert_operator b.count('◯┃╱╲'), :>=, a.count('◯┃╱╲') }
    assert_includes estagios.last, '◯'
  end

  def test_premio_cresce_com_as_vidas
    eco = Arcade::Economy
    assert_operator eco.premio_forca(erros: 0, letras: 6, venceu: true)[:gems],
                    :>, eco.premio_forca(erros: 5, letras: 6, venceu: true)[:gems]
    assert_equal 0, eco.premio_forca(erros: 6, letras: 6, venceu: false)[:gems]
  end
end

class ForcaJogoTest < Minitest::Test
  def test_vitoria_pela_tela
    with_tmpdir do |dir|
      ctx = build_ctx(dir)
      ctx.perfil = ctx.banco.criar_perfil('Ana')
      jogo = Arcade::Games::Forca::Jogo.new(ctx: ctx, rng: Random.new(1), palavra: 'banana')
      jogo.update(keys('xbn'))
      canvas = Arcade::UI::Canvas.new(80, 24)
      jogo.render(canvas)
      tela = canvas.plain_lines.join("\n")
      assert_includes tela, 'Dica: Fruta'
      assert_includes tela, 'B _ N _ N _'
      assert_includes tela, 'Erradas: X'
      jogo.update(keys('a'))
      jogo.update(keys(:enter))
      assert jogo.finished?
      assert jogo.result[:stats][:vitoria]
    end
  end
end
