# Poeira & Pólvora

Jogo **original** de faroeste em mundo aberto feito com **Godot 4.3+**. Tudo é gerado por código: terreno, cidade, personagens, cavalos, vegetação, céu, efeitos, sons e trilha sonora. O projeto não usa nenhum modelo, textura ou áudio externo.

> Vale do Escorpião, 1899. Elias Ventura, um pistoleiro sem rumo, chega à cidade de Pedra Seca, onde a Gangue Varga aterroriza a região.

## Como rodar

1. Instale o [Godot 4.3](https://godotengine.org/download) ou mais novo (versão padrão, não precisa da .NET).
2. Abra o Godot, clique em **Importar** e escolha o arquivo `project.godot` desta pasta.
3. Pressione **F5** para jogar. A primeira importação leva alguns segundos.

O jogo usa o renderizador **Forward+** e precisa de uma placa de vídeo com Vulkan. A qualidade gráfica pode ser trocada no menu de pausa (Esc): Baixa, Média, Alta ou Ultra. A opção Ultra liga SDFGI, TAA e sombras longas.

## Controles

| Ação | Tecla |
|---|---|
| Mover / correr | WASD / Shift |
| Andar devagar | Ctrl |
| Pular (também com o cavalo a galope) | Espaço |
| Mirar / atirar | Botão direito / botão esquerdo |
| **Foco** (câmera lenta: marque alvos clicando e aperte Q de novo para disparar todos) | Q (mirando) |
| Recarregar | R |
| Revólver / rifle | 1 / 2 ou roda do mouse |
| Interagir, montar, desmontar, saquear, esfolar | E |
| Assobiar para o cavalo | H |
| Esporear o cavalo (toques repetidos) | Shift |
| Tônico (cura) | T |
| Trocar o ombro da câmera | V |
| Mapa (clique para marcar destino) | M |
| Pausa / menu | Esc |
| Salvar / carregar | F5 / F9 |

## O que tem no jogo

**Mundo**
- Mapa de 1,6 × 1,6 km com planícies desérticas, mesas e torres de arenito com estratos de rocha, um cânion com rio e montanhas no horizonte. O terreno tem dois níveis de detalhe.
- A cidade de **Pedra Seca**: fachadas falsas, varandas de tábuas, saloon com interior (balcão, garrafas, piano, mesas de pôquer e lustres), xerife, armazém, armeiro, médico, funerária, hotel, igreja com campanário, estábulo, caixa d'água, moinho, forca, cavalos amarrados, carroças e lampiões.
- Ferrovia com dormentes, ponte de cavaletes sobre o rio, estação, postes de telégrafo e um **trem a vapor** que passa de tempos em tempos (com fumaça e apito).
- Outros lugares: Rancho Monteiro (curral, celeiro, poço), acampamento da gangue (barracas, fogueira, torre de vigia), Mina Esperança, cemitério e o velho mirante.
- Cactos saguaro, capim seco que balança com o vento, arbustos, árvores mortas, choupos na beira do rio, bolas de feno rolando, poeira no ar e urubus voando em círculos.

**Visual**
- Ciclo de dia e noite com sol, lua, estrelas, via láctea e nuvens. A "hora dourada" do entardecer é mais longa.
- Iluminação com sombras em cascata, SSAO, SSIL, névoa volumétrica e névoa de distância. Na qualidade Ultra entra também a iluminação global SDFGI.
- Shaders procedurais: terreno com sulcos de estrada, madeira envelhecida com tinta descascando, arenito com estratos, água com refração e capim.
- Pós-processamento cinematográfico: tom quente, vinheta, granulação de filme e o filtro sépia do modo Foco.
- Janelas e lampiões se acendem à noite.

**Jogabilidade**
- Câmera em terceira pessoa por cima do ombro, revólver e rifle de alavanca, recarga bala a bala e tiro na cabeça com dano triplo.
- **Modo Foco**: o tempo desacelera e você marca alvos para disparar em sequência.
- Cavalo com andaduras (passo, trote, meio-galope e galope), fôlego, salto e assobio para chamá-lo.
- Os NPCs têm rotina: moradores passeiam e fogem de tiros. Bandidos se movem lateralmente e atiram. Os ajudantes do xerife perseguem você quando é procurado.
- Fauna: coiotes atacam à noite e cervos fogem. As peles dos animais abatidos podem ser vendidas.
- Sistemas de honra, procurado/recompensa e economia (lojas, bar, médico), além de salvar e carregar.
- História em várias etapas: o xerife, a Gangue Varga, o baú da gangue, um **duelo** ao som do sino, o Bando do Lobo e, por fim, mundo livre com cartazes de recompensa aleatórios e emboscadas na estrada.
- Bússola com marcador de objetivo, mapa com relevo, legendas e notificações.

## Estrutura

```
project.godot          configuração (autoloads Game e Sfx)
scenes/main.tscn       cena principal (o mundo é montado em scripts/main.gd)
scripts/
  main.gd              monta o mundo, NPCs, lojas e opções de depuração
  systems/             game.gd (estado global e controles), sfx.gd (áudio),
                       mission_manager.gd (história), fx.gd (efeitos), interactable.gd
  world/               terrain.gd, sky_cycle.gd, town_builder.gd, props.gd,
                       train.gd, birds.gd, mesh_factory.gd (malhas e materiais procedurais)
  actors/              player.gd, horse.gd, npc.gd, animal.gd e os modelos procedurais
  ui/hud.gd            interface, mapa, menus e tela de título
shaders/               terreno, céu, rocha, madeira, água, capim, folhagem e pós-processamento
audio/                 sons gerados por tools/gen_audio.py
tools/gen_audio.py     sintetizador dos efeitos e da trilha original (Python + NumPy)
```

Para regenerar os sons, rode `python3 tools/gen_audio.py`.

## Opções de teste (linha de comando)

```bash
godot --path . -- --autostart --time=18.5 --stage=1 --at=420,-380,-45 --mount --quality=3
```

- `--autostart`: pula a tela de título.
- `--time=H`: define a hora do dia.
- `--stage=N`: pula para a etapa N da história.
- `--at=x,z[,yaw[,pitch]]`: posiciona o jogador.
- `--mount`: já começa montado.
- `--aim`: força a mira.
- `--shot=arquivo.png --quit=S`: salva uma captura de tela após S segundos e fecha o jogo.
- `--report`: imprime o estado do jogo ao sair.

## Capturas de tela (renderizadas pelo próprio jogo)

| | |
|---|---|
| ![Título](docs/titulo.jpg) | ![Cavalgada ao pôr do sol](docs/cavalgada_por_do_sol.jpg) |
| ![Cidade à noite](docs/cidade_noite.jpg) | ![Acampamento da gangue](docs/acampamento_mira.jpg) |
| ![Saloon](docs/saloon.jpg) | ![Rua ao meio-dia](docs/rua_meio_dia.jpg) |
