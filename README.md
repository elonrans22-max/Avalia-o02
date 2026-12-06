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

**Personagens e cavalos**
- Pessoas e cavalos têm **esqueleto de verdade** (Skeleton3D) e malhas com pesos de pele, geradas por código. As animações são gravadas como clipes do Godot e misturadas por uma AnimationTree.
- Rostos esculpidos por campo de distância (crânio, maçãs do rosto, nariz, lábios, pálpebras), olhos com íris e quatro tipos de rosto. Pele com tom avermelhado nas bochechas e no nariz, barba por fazer, sobrancelhas e sujeira.
- Roupas em camadas: camisa (lisa, xadrez ou listrada), calça de brim, sobretudo longo com aba que balança, colete com corrente de relógio, vestido, xale, lenço, bandana, cinturão com balas e coldre, botas com esporas e chapéus de feltro amassados. Tecido, couro e cabelo têm shaders próprios (trama, desgaste, poeira perto do chão, fios).
- Animações humanas: quatro jeitos de esperar parado (respirando, mudando o peso, polegares no cinto, braços cruzados), andar, trotar, correr e disparar com o pé apoiado no chão sem deslizar, mirar revólver e rifle (a mão de apoio segura a telha do rifle), recarregar, saltar, cavalgar, encolher-se de medo e quedas para frente e para trás. Por cima delas: inclinação da mira, coice da arma, tremor ao levar tiro e a cabeça que acompanha o jogador.
- O cavalo tem anatomia de cavalo: cernelha, garupa, escápula, cotovelo, joelho, jarrete, canela com tendões, boleto, quartela e casco, crina, topete e cauda em mechas, pelagens baias com canelas pretas, meias brancas, listra na cara e tordilho.
- Andaduras com a sequência real dos cascos: **passo** em quatro tempos (lateral), **trote** em pares diagonais, **meio-galope** em três tempos e **galope** em quatro tempos com fase de suspensão. Cada casco apoiado fica parado no chão (cinemática inversa), o corpo sobe e desce, o pescoço acompanha o ritmo e a cauda se levanta na velocidade. Parado, ele descansa uma pata traseira, mexe as orelhas, espanta moscas e pasta.
- Arreios completos: manta, sela de vaqueiro com santo-antônio e patilha, loros e estribos de madeira, barrigueira, alforjes, cobertor enrolado, cabeçada, focinheira, freio e rédeas.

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
  actors/rig/          esqueleto e animações (rig.gd, human_rig.gd, horse_rig.gd),
                       malhas com pesos de pele (skin_mesh.gd, human_mesh.gd,
                       head_gen.gd, horse_mesh.gd)
  tools/preview.gd     cena de prévia para ver personagens, cavalos e animações
  ui/hud.gd            interface, mapa, menus e tela de título
shaders/               terreno, céu, rocha, madeira, água, capim, folhagem e pós-processamento
shaders/char/          pele, olhos, cabelo, tecido, couro e pelagem de cavalo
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

### Cena de prévia de personagens e cavalos

```bash
godot --path . res://scenes/preview.tscn -- --what=horse --speed=16 --rider=1 --cam=1.57,1.6,4.6,1.3
```

- `--what=human|horse|lineup`: uma pessoa, um cavalo ou a fila com seis visuais.
- `--look=N`, `--style=N`: visual e jeito de esperar parado.
- `--state=idle|walk|aim|cower`, `--speed=V`, `--holding=0|1|2`, `--pitch=R`, `--reload=1`, `--death=0|1`.
- Cavalo: `--speed=V` escolhe a andadura (2,2 passo, 5,5 trote, 10 meio-galope, 16,5 galope), `--rider=1`, `--saddle=0`, `--coat=r,g,b`, `--mane=r,g,b`.
- `--cam=ângulo,altura,distância,alvo_y[,alvo_z]`, `--t=S --out=arquivo.png`: salva a imagem após S segundos.

## Capturas de tela (renderizadas pelo próprio jogo)

| | |
|---|---|
| ![Título](docs/titulo.jpg) | ![Cavalgada ao pôr do sol](docs/cavalgada_por_do_sol.jpg) |
| ![Cidade à noite](docs/cidade_noite.jpg) | ![Acampamento da gangue](docs/acampamento_mira.jpg) |
| ![Saloon](docs/saloon.jpg) | ![Rua ao meio-dia](docs/rua_meio_dia.jpg) |
| ![Personagens](docs/personagens.jpg) | ![Cavalo e cavaleiro](docs/cavalo_e_cavaleiro.jpg) |

Andaduras do cavalo (linhas: passo, trote, meio-galope e galope; colunas: quatro momentos do ciclo):

![Andaduras](docs/andaduras.jpg)
