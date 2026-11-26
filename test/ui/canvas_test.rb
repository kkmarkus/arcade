# frozen_string_literal: true

require 'test_helper'

class CanvasTest < Minitest::Test
  Canvas = Arcade::UI::Canvas
  Text = Arcade::UI::Text

  def test_largura_visivel_de_emoji_e_acentos
    assert_equal 2, Text.width('🍒')
    assert_equal 4, Text.width('ação')
    assert_equal 6, Text.width('💎 123')
  end

  def test_emoji_ocupa_duas_celulas_e_mantem_alinhamento
    c = Canvas.new(10, 2)
    c.write(0, 0, '🍒x')
    c.write(0, 1, 'abc')
    assert_equal '🍒', c.char_at(0, 0)
    assert_equal Canvas::CONT, c.char_at(1, 0)
    assert_equal 'x', c.char_at(2, 0)
    assert_equal 'c', c.char_at(2, 1)
    # Cada linha plana tem a mesma largura visível.
    assert_equal([10, 10], c.plain_lines.map { |l| Text.width(l) })
  end

  def test_sobrescrever_metade_de_emoji_limpa_a_outra
    c = Canvas.new(6, 1)
    c.write(0, 0, '🍒')
    c.write(1, 0, 'z')
    assert_equal ' ', c.char_at(0, 0)
    assert_equal 'z', c.char_at(1, 0)
    assert_equal 6, Text.width(c.plain_lines.first)
  end

  def test_emoji_que_nao_cabe_no_fim_vira_espaco
    c = Canvas.new(3, 1)
    c.write(2, 0, '🍒')
    assert_equal '   ', c.plain_lines.first
  end

  def test_recorte_fora_dos_limites
    c = Canvas.new(5, 2)
    c.write(-2, 0, 'abcdefg')
    c.write(0, 5, 'nada')
    assert_equal 'cdefg', c.plain_lines.first
  end

  def test_flush_escreve_so_linhas_alteradas_num_unico_write
    c = Canvas.new(10, 3)
    io = CountingIO.new
    c.write(0, 0, 'primeira')
    c.flush(io)
    assert_equal 1, io.writes
    assert_includes io.data, "\e[2J"

    io.reset
    c.write(0, 1, 'mudou')
    c.flush(io)
    assert_equal 1, io.writes
    assert_includes io.data, "\e[2;1H"
    refute_includes io.data, "\e[1;1H"
    refute_includes io.data, "\e[3;1H"

    io.reset
    assert_equal 0, c.flush(io)
    assert_equal 0, io.writes
  end

  def test_invalidate_forca_redesenho_completo
    c = Canvas.new(4, 2)
    c.flush(CountingIO.new)
    c.invalidate!
    io = CountingIO.new
    c.flush(io)
    assert_includes io.data, "\e[1;1H"
    assert_includes io.data, "\e[2;1H"
  end

  def test_view_desloca_e_recorta
    c = Canvas.new(10, 3)
    v = c.view(2, 1, 4, 1)
    v.write(0, 0, 'abcdef')
    v.write(0, 1, 'fora')
    assert_equal '  abcd    ', c.plain_lines[1]
    assert_equal ' ' * 10, c.plain_lines[2]
  end

  def test_estilos_entram_no_frame
    c = Canvas.new(3, 1)
    c.write(0, 0, 'ab', "\e[1m")
    assert_includes c.line_with_styles(0), "\e[1mab"
  end

  class CountingIO
    attr_reader :writes, :data

    def initialize = reset

    def reset
      @writes = 0
      @data = +''
    end

    def write(str)
      @writes += 1
      @data << str
    end

    def flush = nil
  end
end
