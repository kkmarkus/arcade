# frozen_string_literal: true

module Arcade
  module UI
    # Textos da interface. pt-BR é o idioma padrão e a referência completa;
    # outros idiomas caem para pt-BR quando falta alguma chave.
    class I18n
      IDIOMAS = { 'pt-BR' => 'Português (Brasil)', 'en' => 'English' }.freeze
      PADRAO = 'pt-BR'

      TEXTOS = { 'pt-BR' => {}, 'en' => {} }.freeze

      def self.registrar(idioma, textos)
        TEXTOS.fetch(idioma).merge!(textos)
      end

      attr_reader :idioma

      def initialize(idioma = PADRAO)
        @idioma = TEXTOS.key?(idioma) ? idioma : PADRAO
      end

      def t(key, **vars)
        text = TEXTOS[@idioma][key] || TEXTOS[PADRAO][key] || key.to_s
        vars.empty? ? text : format(text, **vars)
      rescue KeyError, ArgumentError
        text
      end

      def chaves(idioma = PADRAO) = TEXTOS.fetch(idioma).keys
    end
  end
end

require_relative 'i18n/pt_br'
require_relative 'i18n/en'
