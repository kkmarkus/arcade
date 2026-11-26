# frozen_string_literal: true

require 'openssl'
require 'securerandom'

module Arcade
  module Store
    # PIN opcional de 4 dígitos, guardado como PBKDF2-SHA256 com salt aleatório.
    #
    # Importante: isso só evita que outra pessoa entre no seu perfil pelo menu.
    # Quem tem acesso ao arquivo local pode editá-lo à vontade (mudar gems, apagar o PIN);
    # não há como impedir isso sem um servidor, e não fingimos o contrário.
    module Pin
      ITERACOES = 50_000
      FORMATO = /\A[0-9]{4}\z/

      module_function

      def valido?(pin) = pin.is_a?(String) && pin.match?(FORMATO)

      def gerar(pin, iteracoes: ITERACOES)
        raise ArgumentError, 'PIN deve ter 4 dígitos' unless valido?(pin)

        salt = SecureRandom.hex(16)
        { 'salt' => salt, 'iter' => iteracoes, 'hash' => derivar(pin, salt, iteracoes) }
      end

      def confere?(registro, pin)
        return true if registro.nil?
        return false unless valido?(pin)

        esperado = registro['hash'].to_s
        calculado = derivar(pin, registro['salt'].to_s, registro['iter'].to_i)
        esperado.bytesize == calculado.bytesize && OpenSSL.fixed_length_secure_compare(esperado, calculado)
      end

      def derivar(pin, salt, iteracoes)
        OpenSSL::KDF.pbkdf2_hmac(pin, salt: salt, iterations: iteracoes, length: 32, hash: 'sha256').unpack1('H*')
      end
    end
  end
end
