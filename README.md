# Arcade

Fliperama de terminal em Ruby: um só programa com perfis, moeda virtual (💎 gems),
ranking, configurações e 8 jogos. A interface é em português do Brasil (com inglês
como opção) e roda em Linux, macOS e Windows (Windows Terminal), sem `stty` nem
`system('clear')`.

| Jogo | Tipo | Em uma linha |
|---|---|---|
| Cobrinha | habilidade | coma as maçãs sem bater; fica mais rápida |
| Quina | habilidade | descubra a palavra de 5 letras em 6 tentativas |
| Jogo da Velha | habilidade | contra o computador (3 níveis) ou 2 jogadores |
| Caça-Níquel | aposta | 3 rolos, apostas de 10/50/100 |
| Vinte e Um | aposta | baralho de 52 cartas, dealer para no 17, Double or Nothing |
| Bum! | habilidade | abra o campo sem pisar nas minas |
| Forca | habilidade | adivinhe a palavra pela categoria |
| Par Perfeito | habilidade | junte peças iguais no tabuleiro 4×4 |

## Instalação

Requisitos: **Ruby 3.3+** e um terminal com pelo menos **80×24**.

```bash
git clone git@github.com:kkmarkus/arcade.git
cd arcade
bundle install
bin/arcade
```

No Windows, use o **Windows Terminal** e rode `ruby bin/arcade`.

Dependências: `unicode-display_width` (largura de emojis e acentos). Em
desenvolvimento, também `minitest`, `rake` e `rubocop`. O resto é biblioteca padrão
(`io/console`, `json`, `openssl`).

> Em Linux sem o pacote `ruby-dev`, o `bundle install` pode falhar ao compilar a gem
> `json`. Instale `ruby-dev` (Debian/Ubuntu) ou use `gem install --user-install rubocop
> unicode-display_width` e rode `bundle install --local`.

### Variáveis de ambiente

| Variável | Efeito |
|---|---|
| `ARCADE_DATA_DIR` | pasta dos dados (útil para testar sem mexer nos seus perfis) |
| `NO_COLOR` | desliga as cores ([no-color.org](https://no-color.org)); vence a configuração |
| `COLORTERM=truecolor` | ativa a paleta de 24 bits no modo de cores automático |

### Onde ficam os dados

- Linux/macOS: `~/.local/share/arcade/arcade.json` (ou `$XDG_DATA_HOME/arcade/`)
- Windows: `%APPDATA%\arcade\arcade.json`

A gravação é atômica: o arquivo novo vai para `arcade.json.tmp`, recebe `fsync`, o atual
é copiado para `arcade.json.bak` e só então o `.tmp` é renomeado. Se o JSON estiver
corrompido, o arquivo ruim é guardado como `arcade.json.corrompido-<data>`, o `.bak` é
restaurado e o arcade avisa na tela. O programa se recusa a sobrescrever perfis
existentes com dados vazios. O arquivo tem um campo `version` e migra sozinho de
formatos antigos.

Os dados são gravados ao fim de cada partida ou aposta e em ações explícitas (criar
perfil, mudar configuração), não a cada tecla.

## Como jogar

Em todas as telas: **setas** navegam, **Enter** confirma, **Esc** volta (no meio de
uma partida, pergunta antes) e **Ctrl+C** fecha o arcade restaurando o terminal.
Qualquer tecla pula as animações.

| Jogo | Controles |
|---|---|
| Cobrinha | setas ou WASD; **P** pausa. A casa que o rabo está deixando é livre |
| Quina | digite a palavra e Enter; ⌫ apaga. `[A]` lugar certo, `(A)` em outro lugar, ` a ` não está. Acentos não importam |
| Jogo da Velha | setas + Enter, ou digite a casa (`A1` a `C3`; letra = linha, número = coluna) |
| Caça-Níquel | ←→ escolhe a aposta, Enter ou Espaço gira |
| Vinte e Um | ←→ aposta, Enter dá as cartas; **H**/↓ pede, **P**/Enter para; depois de ganhar, **S** arrisca no Double or Nothing e **N** recebe |
| Bum! | setas movem, Enter/Espaço abre, **F** marca bandeira. Enter num número com as bandeiras certas abre as vizinhas |
| Forca | digite letras; a categoria é a dica; 6 erros completam o desenho |
| Par Perfeito | setas ou WASD. Sair no meio guarda a pontuação |

### Perfis, gems e ranking

- Cada perfil começa com 💎 200 e pode ter um **PIN de 4 dígitos** (PBKDF2-SHA256 com
  salt). O PIN só impede outra pessoa de entrar no seu perfil pelo menu. **Ele não
  protege o arquivo**: quem tem acesso ao `arcade.json` pode editá-lo à vontade, e não
  há como impedir isso sem um servidor.
- **Bônus diário**: 💎 100 no primeiro login de cada dia, para ninguém ficar preso com
  saldo zero.
- **Streak** nos jogos de habilidade: vitórias seguidas multiplicam o prêmio por
  x1 / x1,25 / x1,5 / x1,75 / x2 (a partir da 5ª). Uma derrota zera.
- **Limite diário** de 600 gems somando os jogos de habilidade.
- **Modo 2 jogadores** não vale gems, streak nem ranking.
- **Ranking**: os 10 melhores de cada jogo, com uma aba por jogo (←→). Nos jogos de
  aposta, vale o maior lucro numa rodada.
- **Perfil**: saldo, streak e estatísticas de cada jogo.
- **Configurações**: velocidade da Cobrinha, cores (automático, truecolor, 16 cores ou
  sem cores), som (bipe `\a`) e idioma (pt-BR ou inglês). Valem na hora.

### Jogos de aposta: retorno médio

Todas as regras de prêmio, pesos e chances ficam em
[`lib/arcade/economy.rb`](lib/arcade/economy.rb). As telas de pagamento leem as mesmas
constantes que o cálculo. O teste [`test/economy/rtp_test.rb`](test/economy/rtp_test.rb)
simula 1.000.000 de rodadas com seed fixa e falha se o retorno sair de 90%–97%:

| Jogo | Retorno |
|---|---|
| Caça-Níquel | 94,96% exato (6230/6561); 94,54% na simulação |
| Vinte e Um, estratégia básica | 96,30% |
| Vinte e Um, sempre arriscando o Double or Nothing | 92,92% |
| Vinte e Um, imitando o dealer | 92,84% |

No Vinte e Um, a vitória paga 1:1, o blackjack natural paga 11:10, o empate devolve a
aposta e o Double or Nothing tem 48% de chance. A aposta é descontada ao dar as cartas
e o retorno é liquidado uma única vez. Sair no meio de uma mão perde a aposta (o jogo
avisa antes). Sair, ou dar Ctrl+C, durante a oferta de Double or Nothing paga o que já
estava garantido.

## Estrutura

```
bin/arcade                  executável
lib/arcade.rb               carrega tudo e monta o app
lib/arcade/core/            terminal, input, relógio, cenas, interface Game, sessão de apostas
lib/arcade/ui/              canvas com diff, tema, widgets, textos (i18n) e telas
lib/arcade/store/           perfis, persistência atômica, migrações, PIN, ranking
lib/arcade/economy.rb       TODAS as regras de prêmio e chances
lib/arcade/games/<jogo>/    regras.rb (lógica pura) + jogo.rb (tela)
data/palavras.txt           banco de palavras: "palavra;categoria"
test/                       minitest
```

O núcleo tem algumas garantias:

- O canvas desenha numa matriz e, a cada frame, escreve **só as linhas que mudaram, num
  único `write`**.
- A lógica avança em ticks fixos (60/s) e a tela só é redesenhada quando algo muda.
- As teclas são lidas sem bloquear: `read_nonblock` no Unix e uma thread com `getch` no
  Windows. Elas ficam numa fila entre frames, e uma seta que chega partida em duas
  leituras é juntada.

## Como adicionar um jogo

1. Crie `lib/arcade/games/meu_jogo/regras.rb` com a lógica **pura**: sem `puts`/`gets`,
   recebendo `rng:` para ser determinística nos testes.
2. Crie `lib/arcade/games/meu_jogo/jogo.rb` com uma subclasse de `Core::Game`. Ela
   aparece sozinha no menu, sem precisar registrar em lugar nenhum.

```ruby
# frozen_string_literal: true

require_relative '../../core/game'
require_relative '../../ui/layout'
require_relative '../../ui/chrome'
require_relative '../../economy'
require_relative 'regras'

module Arcade
  module Games
    module MeuJogo
      class Jogo < Core::Game
        info id: :meu_jogo, nome: 'Meu Jogo', tipo: :habilidade, ordem: 9,
             descricao: 'Uma frase que aparece no menu.'
        # Opcional: escolhas antes da partida, que chegam como keyword no initialize:
        #   opcoes: [{ chave: :nivel, titulo: :chave_i18n, valores: [%i[facil facil], %i[medio medio]] }]

        def initialize(ctx:, rng: Random.new, modo: :solo, **)
          super(ctx: ctx, rng: rng, modo: modo)
          @regras = Regras.new(rng: rng)
        end

        # Recebe as teclas do tick (Core::Key: key = :up/:enter/:char..., char = 'a').
        def update(input_events)
          input_events.each { |e| @regras.jogar(e) }
          invalidate! unless input_events.empty? # só redesenha quando algo muda
        end

        def render(canvas)
          view = UI::Layout.frame(canvas, 80, 24)
          UI::Chrome.header(view, ctx, 'Meu Jogo')
          view.write(2, 4, "Pontos: #{@regras.pontos}", theme[:destaque])
          UI::Chrome.footer(view, ctx, [['Enter', t(:jogar)], ['Esc', t(:sair)]])
        end

        def finished? = @regras.acabou?

        # Gems "brutas": streak, limite diário e gravação ficam com Economy/Banco.
        def result
          { gems: @regras.pontos / 10, pontos: @regras.pontos, stats: { vitoria: @regras.venceu? } }
        end
      end
    end
  end
end
```

3. Coloque as constantes de prêmio do jogo em `economy.rb`, junto com as dos outros, e
   use-as no `result`.
4. Textos: adicione as chaves em `lib/arcade/ui/i18n/pt_br.rb` e `en.rb`. Um teste
   garante que todas as chaves em pt-BR existem em inglês. A descrição em inglês do
   menu usa a chave `descricao_<id>`.
5. Para um **jogo de aposta**, use `tipo: :aposta` e `aposta_minima:`, e receba
   `sessao:` no `initialize`. Chame `sessao.apostar!(valor)` antes de revelar o
   resultado e `sessao.liquidar(aposta:, retorno:)` uma única vez por rodada. Faça
   `result` devolver `nil`, e acrescente a simulação do jogo em `rtp_test.rb`.
6. Escreva `test/games/meu_jogo_test.rb`, testando as regras com seed fixa.

## Desenvolvimento

```bash
bundle exec rake test     # testes (~70 s: inclui as simulações de 1.000.000 de rodadas)
bundle exec rubocop       # estilo
bundle exec rake          # os dois
```

O GitHub Actions ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)) roda os testes
e o rubocop em Ubuntu, macOS e Windows com Ruby 3.3.

Para jogar com dados descartáveis:

```bash
ARCADE_DATA_DIR=/tmp/arcade-teste bin/arcade
```
