# frozen_string_literal: true

Arcade::UI::I18n.registrar(
  'pt-BR',
  {
    # Terminal
    terminal_pequeno: 'Terminal pequeno demais',
    terminal_tamanho: 'Atual: %<w>dx%<h>d — mínimo: %<min_w>dx%<min_h>d',
    terminal_aumente: 'Aumente a janela ou diminua a fonte.',

    # Geral
    qualquer_tecla: 'pressione qualquer tecla',
    sim: 'Sim',
    nao: 'Não',
    navegar: 'navegar',
    escolher: 'escolher',
    confirmar: 'confirmar',
    voltar: 'voltar',
    digitar: 'digitar',
    sair: 'Sair',
    atencao: 'Atenção',

    # Login / perfis
    subtitulo: 'fliperama de terminal',
    quem_joga: 'Quem vai jogar?',
    novo_perfil: 'Novo perfil',
    entrar: 'Entrar',
    pin_de: 'PIN de %<nome>s',
    pin_errado: 'PIN incorreto. Tentativas restantes: %<restantes>d',
    qual_nome: 'Qual é o seu nome?',
    nome_regras: 'até 16 caracteres: letras, números, espaço, - e _',
    quer_pin: 'Proteger o perfil de %<nome>s com PIN?',
    pin_aviso: 'O PIN só impede outra pessoa de entrar pelo menu; não protege o arquivo.',
    sem_pin: 'Sem PIN',
    definir_pin: 'Definir PIN de 4 dígitos',
    digite_pin: 'Digite um PIN de 4 dígitos',
    confirme_pin: 'Confirme o PIN',
    pins_diferentes: 'Os PINs não conferem. Tente de novo.',
    nome_invalido: 'Nome inválido.',
    nome_vazio: 'Digite um nome.',
    nome_longo: 'Nome longo demais.',
    nome_existe: 'Já existe um perfil com esse nome.',
    bonus_titulo: 'Bônus diário!',
    bonus_texto: 'Você ganhou 💎 %<gems>d gems por entrar hoje.',

    # Avisos de persistência
    aviso_arquivo_corrompido: 'O arquivo de dados estava corrompido (cópia guardada como .corrompido-*).',
    aviso_backup_restaurado: 'O backup (.bak) foi restaurado com sucesso.',
    aviso_sem_backup: 'Não havia backup: começando com dados novos.',
    aviso_backup_corrompido: 'O backup também estava corrompido: começando com dados novos.',
    aviso_arquivo_sumiu_bak_restaurado: 'O arquivo de dados sumiu; usando o backup (.bak).',
    aviso_dados_migrados: 'Seus dados foram atualizados para o formato novo.',

    # Menu principal
    menu_principal: 'Menu',
    ola: 'Olá, %<nome>s!',
    streak_atual: 'Vitórias seguidas: %<n>d (bônus x%<mult>s)',
    jogos: 'Jogos',
    jogar: 'jogar',
    sem_jogos: '(nenhum jogo instalado)',
    trocar_jogador: 'Trocar jogador',
    trocar_jogador_dica: 'Volta para a tela de perfis.',
    sair_dica: 'Fecha o arcade. Seus dados já estão salvos.',
    recorde_partidas: 'Recorde: %<melhor>d · Partidas: %<partidas>d',

    # Partida / resultado
    sair_partida: 'Sair da partida?',
    sair_partida_texto: 'A partida conta como derrota e não vale gems.',
    jogar_de_novo: 'Jogar de novo',
    voltar_menu: 'Voltar ao menu',
    saldo_da_rodada: 'Resultado: %<gems>s gems',
    vitoria: '★ Vitória! ★',
    fim_de_jogo: 'Fim de jogo',
    pontos: 'Pontos',
    gems_base: 'Gems da partida',
    multiplicador_streak: 'Multiplicador (streak)',
    gems_ganhas: 'Gems recebidas',
    saldo: 'Saldo',
    limite_diario_atingido: 'Limite diário de %<limite>d gems em jogos de habilidade atingido.',
    dois_jogadores_sem_gems: 'Modo 2 jogadores não vale gems nem ranking.',
    streak_agora: 'Vitórias seguidas: %<n>d',
    posicao_ranking: 'Você está em #%<pos>d no ranking deste jogo!',

    # Jogos: comum
    pausado: 'PAUSADO — P para continuar',
    mover: 'mover',
    pausar: 'pausar',
    apagar: 'apagar',
    continuar_enter: 'Pressione qualquer tecla para continuar.',

    # Cobrinha
    cobrinha_titulo: 'Cobrinha · maçãs: %<macas>d (meta %<meta>d)',
    cobrinha_bateu: 'Bateu! Fim de jogo',
    cobrinha_lotou: 'Você encheu a grade inteira!',

    # Quina
    quina_titulo: 'Quina · tentativas restantes: %<restantes>d',
    chutar: 'chutar',
    quina_curta: 'A palavra precisa ter 5 letras.',
    quina_desconhecida: 'Essa palavra não está no dicionário.',
    quina_acertou: 'Acertou em %<n>d tentativa(s)!',
    quina_era: 'Não foi dessa vez. A palavra era %<palavra>s.',
    quina_certa: 'lugar certo',
    quina_presente: 'em outro lugar',
    quina_ausente: 'não está na palavra'
  }
)
