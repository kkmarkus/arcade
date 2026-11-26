# frozen_string_literal: true

require 'test_helper'

class KeyParserTest < Minitest::Test
  P = Arcade::Core::KeyParser

  def names(data) = P.parse(data).map(&:to_s)

  def test_setas_csi_e_ss3
    assert_equal %w[up down right left], names("\e[A\e[B\e[C\e[D")
    assert_equal %w[up down right left], names("\eOA\eOB\eOC\eOD")
  end

  def test_enter_backspace_tab
    assert_equal %w[enter enter backspace backspace tab], names("\r\n\x7F\b\t")
  end

  def test_esc_sozinho
    assert_equal %w[esc], names("\e")
    assert_equal %w[esc a], names("\ea")
  end

  def test_ctrl_c_vira_interrupt
    assert_equal [:interrupt], P.parse("\x03").map(&:key)
  end

  def test_utf8_e_acentos
    assert_equal %w[ç ã A], names('çãA')
    assert P.parse('é').first.letter?
  end

  def test_varias_teclas_no_mesmo_pacote
    assert_equal %w[a up b enter], names("a\e[Ab\r")
  end

  def test_codigos_do_console_windows
    assert_equal %w[up down right left], names("\xE0H\xE0P\xE0M\xE0K".b)
  end

  def test_sequencia_desconhecida_e_ignorada
    assert_equal %w[x], names("\e[15~x")
  end

  def test_parse_partial_guarda_inicio_de_sequencia
    eventos, resto = P.parse_partial("a\e[")
    assert_equal %w[a], eventos.map(&:to_s)
    assert_equal "\e[".b, resto
    eventos, resto = P.parse_partial("\e[Ab")
    assert_equal %w[up b], eventos.map(&:to_s)
    assert_empty resto
  end

  def test_helpers_de_key
    key = P.parse('p').first
    assert key.char?('P')
    assert key.char?
    refute key.digit?
    assert P.parse('7').first.digit?
  end
end
