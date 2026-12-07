# Poeira & Pólvora

Jogo **original** de faroeste em mundo aberto feito com **Godot 4.7**. Tudo é gerado por código: terreno, cidade, personagens, cavalos, vegetação, céu, efeitos, sons e trilha sonora. O projeto não usa modelos nem áudio externos; a única exceção são **oito texturas fotográficas de tecido e couro do [Poly Haven](https://polyhaven.com)**, de domínio público (CC0), aplicadas nas roupas e nos arreios (veja `assets/textures/polyhaven/CREDITOS.md`).

> Vale do Escorpião, 1899. Elias Ventura, um pistoleiro sem rumo, chega à cidade de Pedra Seca, onde a Gangue Varga aterroriza a região.

## Como rodar

1. Instale o [Godot 4.7](https://godotengine.org/download) (versão padrão, não precisa da .NET).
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
- A cidade de **Pedra Seca**: fachadas falsas, varandas de tábuas, saloon com interior (balcão, garrafas, piano, mesas de pôquer e lustres), xerife, armazém, armeiro, médico, funerária, hotel, igreja com campanário, estábulo, caixa d'água, forca, cavalos amarrados, carroças e lampiões.
- **Cataventos** de fazenda nas duas entradas da cidade, no rancho e atrás das casas: torre treliçada com escada e plataforma, roda de pás de chapa galvanizada com ferrugem, leme que vira a roda contra o vento, manivela e vara da bomba subindo e descendo, caixa d'água de aduelas e cocho. A roda tem inércia: acelera nas rajadas, desacelera na calmaria e, quando o vento passa do limite, o leme dobra e tira a roda do vento. O rangido acompanha a velocidade.
- Ferrovia com dormentes, ponte de cavaletes sobre o rio, estação, postes de telégrafo e um **trem a vapor** que passa de tempos em tempos e **para na estação de Pedra Seca**: apita de longe, o agente toca a sineta da plataforma, o sino da locomotiva badala enquanto ela freia (frenagem calculada para os vagões de passageiros pararem na plataforma), os freios guincham nos últimos metros e o vapor escapa ao parar. Parado, o motor fica em marcha lenta; o condutor anuncia a parada e depois chama "todos a bordo", o trem apita e sai acelerando, soltando baforadas grossas. O ritmo do "tchuc-tchuc" e as rodas acompanham a velocidade.
- Outros lugares: Rancho Monteiro (curral, celeiro, poço), acampamento da gangue (barracas, fogueira, torre de vigia), Mina Esperança, cemitério e o velho mirante.
- Cactos saguaro, capim seco que balança com o vento, arbustos, árvores mortas, choupos na beira do rio, bolas de feno rolando, poeira no ar e urubus voando em círculos.
- **Vento e poeira**: o vento tem rajadas. Nelas o capim deita mais, a poeira no ar engrossa, lençóis de poeira rasteira varrem o chão e o som do vento sobe, com uivos e lufadas vindas de lados diferentes. De tempos em tempos um **redemoinho de poeira** aparece a barlavento, anda serpenteando com o vento (coluna em espiral, mais larga no alto, com saia de poeira girando no chão e chiado próprio) e arrasta as bolas de feno que encontra.

**Visual**
- Ciclo de dia e noite com sol, lua, estrelas, via láctea e nuvens. A "hora dourada" do entardecer é mais longa.
- Iluminação com sombras em cascata, SSAO, SSIL, névoa volumétrica e névoa de distância. Na qualidade Ultra entra também a iluminação global SDFGI.
- Shaders procedurais: terreno com sulcos de estrada, madeira envelhecida com tinta descascando, arenito com estratos, água com refração e capim.
- Pós-processamento cinematográfico: tom quente, vinheta, granulação de filme e o filtro sépia do modo Foco.
- Janelas e lampiões se acendem à noite.

**Personagens e cavalos**
- Pessoas e cavalos têm **esqueleto de verdade** (Skeleton3D) e malhas com pesos de pele, geradas por código. As animações são gravadas como clipes do Godot e misturadas por uma AnimationTree.
- Rostos esculpidos por campo de distância, com malha mais densa (120 × 92 pontos): crânio, arco das maçãs do rosto, mandíbula com ângulo marcado, queixo, nariz com dorso, ponta, columela, asas e narinas, lábios com arco do cupido, filtro e sulco do queixo, pálpebras que envolvem o globo do olho e dobra sob a arcada. Olhos com íris e seis tipos de rosto (dois femininos). Pele com tom avermelhado nas bochechas e no nariz, barba por fazer, sobrancelhas e sujeira.
- Roupas em camadas: camisa (lisa, xadrez ou listrada), calça de brim, sobretudo longo com aba que balança, colete com corrente de relógio, vestido, xale, lenço, bandana, cinturão com balas e coldre, botas com esporas e chapéus de feltro amassados. Tecido, couro e cabelo têm shaders próprios (trama, desgaste, poeira perto do chão, fios).
- **Texturas fotográficas (Poly Haven, CC0)**: linho nas camisas e lenços, brim nas calças, lã nos casacos e mantas, camurça no feltro dos chapéus, cetim nos vestidos, couro nas botas, cinturões, coldres e na sela, couro fino nas luvas, rédeas e alforjes, e juta na barrigueira e no cobertor enrolado. Cada textura tem mapa de cor, rugosidade, oclusão e normais, no tamanho real do tecido (o brim repete a cada 10 cm, o couro a cada 40 cm). A cor continua sendo a de cada personagem: a textura entra com a trama, o grão, o relevo e o brilho. As malhas com esqueleto não têm tangentes, então o mapa de normais usa uma base tangente calculada por derivadas na tela.
- Animações humanas: quatro jeitos de esperar parado (respirando, mudando o peso, polegares no cinto, braços cruzados), andar, trotar, correr e disparar com o pé apoiado no chão sem deslizar, mirar revólver e rifle (a mão de apoio segura a telha do rifle), recarregar, saltar, cavalgar, encolher-se de medo e quedas para frente e para trás. Por cima delas: inclinação da mira, coice da arma, tremor ao levar tiro e a cabeça que acompanha o jogador.
- O cavalo tem anatomia de cavalo: cernelha, garupa, escápula, cotovelo, joelho, jarrete, canela com tendões, boleto, quartela e casco, crina, topete e cauda em mechas, pelagens baias com canelas pretas, meias brancas, listra na cara e tordilho.
- Andaduras com a sequência real dos cascos: **passo** em quatro tempos (lateral), **trote** em pares diagonais, **meio-galope** em três tempos e **galope** em quatro tempos com fase de suspensão. Cada casco apoiado fica parado no chão (cinemática inversa), o corpo sobe e desce, o pescoço acompanha o ritmo e a cauda se levanta na velocidade. Parado, ele descansa uma pata traseira, mexe as orelhas, espanta moscas e pasta.
- Arreios completos: manta, sela de vaqueiro com santo-antônio e patilha, loros e estribos de madeira, barrigueira, alforjes, cobertor enrolado, cabeçada, focinheira, freio e rédeas.

**Jogabilidade**
- Câmera em terceira pessoa por cima do ombro, revólver e rifle de alavanca, recarga bala a bala e tiro na cabeça com dano triplo.
- **Armas detalhadas e com mecanismo**: revólver de ação simples com cano redondo, armação cementada recortada de perfil com todas as quinas arredondadas (dorso que contorna o cão, escudo de recuo redondo atrás do tambor), tambor chanfrado com estrias e seis câmaras, cão serrilhado, guarda-mato de latão e cabo de nogueira quadriculada; rifle de alavanca com caixa de latão gravada, cano oitavado, tubo do carregador, guarda-mão e coronha de nogueira com soleira de aço. Os materiais são procedurais (aço oxidado com desgaste nas quinas e riscos, cementado em manchas azuis e palha, latão com pátina, nogueira com veios, poros e verniz). Tudo se mexe: o cão arma e gira o tambor, o gatilho recua, a arma dá o coice; cada câmara mostra o cartucho vivo, o estojo deflagrado ou fica vazia; na recarga a portinhola abre, a vareta joga fora os estojos um por um e cada cartucho entra girando o tambor. No rifle a alavanca abre depois do tiro, o ferrolho recua e o estojo salta girando. Os estojos têm física e tilintam no chão.
- **Balística simulada**: cada bala sai do cano com a velocidade da arma, cai com a gravidade, perde velocidade com o arrasto do ar e é testada contra o mundo a cada passo (não atravessa nada). As miras são zeradas (25 m no revólver, 100 m no rifle), então de longe é preciso mirar mais alto. Balas que raspam em superfícies duras podem ricochetear, quem está perto da trajetória ouve o estalo da bala passando, e os NPCs calculam o avanço para acertar alvos em movimento. Fumaça de pólvora negra no disparo.
- **Modo Foco**: o tempo desacelera e você marca alvos para disparar em sequência.
- Cavalo com andaduras (passo, trote, meio-galope e galope), fôlego, salto e assobio para chamá-lo.
- Os NPCs têm rotina: moradores passeiam e fogem de tiros. Bandidos se movem lateralmente e atiram. Os ajudantes do xerife perseguem você quando é procurado.
- **Moradores a cavalo** percorrem a estrada principal: atravessam a cidade a passo, saem a trote (às vezes a meio-galope), dão meia-volta e voltam pela outra mão. Param para não atropelar você ou pedestres, guardam distância uns dos outros, cumprimentam quem passa e falam com você quando você fica no caminho. Ao ouvir tiros fogem a galope; se o cavaleiro cai, o cavalo segue sozinho.
- **Conversas entre moradores**: dois moradores que se encontram param, se viram um para o outro, se olham e conversam (catorze conversas originais sobre a seca, o trem, o preço do boi, o vento, os forasteiros...). As falas aparecem em balões sobre a cabeça de quem fala, com murmúrio de voz masculina ou feminina, e na legenda quando você está perto. Um tiro interrompe a conversa.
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
  systems/ballistics.gd  balas simuladas (gravidade, arrasto, ricochete, estalo)
  systems/dialogues.gd   conversas entre moradores, balões e cumprimentos
  world/               terrain.gd, sky_cycle.gd, town_builder.gd, props.gd,
                       train.gd, birds.gd, mesh_factory.gd (malhas e materiais procedurais),
                       windmill.gd (catavento), dust_devil.gd (redemoinho de poeira)
  actors/              player.gd, horse.gd, npc.gd, rider_npc.gd (moradores a cavalo),
                       animal.gd e os modelos procedurais
  actors/weapons/      gun_model.gd: revólver e rifle com peças móveis e estojos
  actors/rig/          esqueleto e animações (rig.gd, human_rig.gd, horse_rig.gd),
                       malhas com pesos de pele (skin_mesh.gd, human_mesh.gd,
                       head_gen.gd, horse_mesh.gd), char_tex.gd (texturas Poly Haven)
  tools/preview.gd     cena de prévia para ver personagens, cavalos e animações
  ui/hud.gd            interface, mapa, menus e tela de título
shaders/               terreno, céu, rocha, madeira, água, capim, folhagem e pós-processamento
shaders/char/          pele, olhos, cabelo, tecido, couro e pelagem de cavalo
shaders/weapons/       aço oxidado, cementado, latão, nogueira e chumbo das armas
assets/textures/polyhaven/  texturas CC0 de tecido e couro (créditos em CREDITOS.md)
shaders/galvanized.gdshader  chapa galvanizada com ferrugem (cataventos)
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
- `--talk`: coloca dois moradores conversando na frente do jogador.
- `--train=X`: põe o trem andando já na posição X (a estação fica em X = -51).
- `--report`: imprime o estado do jogo ao sair (NPCs, cavaleiros, conversas, trem); com `--report-riders` lista também cada cavaleiro e os cataventos.

### Cena de prévia de personagens, cavalos, armas e objetos

```bash
godot --path . res://scenes/preview.tscn -- --what=horse --speed=16 --rider=1 --cam=1.57,1.6,4.6,1.3
```

- `--what=human|horse|lineup|guns|windmill|devil|faces`: uma pessoa, um cavalo, a fila com seis visuais, as armas ampliadas, o catavento, o redemoinho ou os seis rostos sem chapéu (`--only=N` mostra só um).
- `--notex=1`: desliga as texturas do Poly Haven, para comparar com os shaders só procedurais.
- Armas: `--gunact=cock|fire|reload|spent` e `--firedt=S` (o disparo acontece S segundos antes da captura).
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
| ![Catavento na entrada da cidade](docs/catavento_entrada.jpg) | ![Trem parado na estação, com o condutor anunciando a parada](docs/trem_estacao.jpg) |
| ![Moradores a cavalo na rua principal](docs/cavaleiros.jpg) | ![Conversa entre moradores, com balão e legenda](docs/conversa.jpg) |

Revólver e rifle (no alto, os dois de lado; embaixo, o revólver de perto pelos dois lados, com o cão armado, e o rifle com a alavanca abrindo depois do tiro):

![Armas](docs/armas.jpg)

Texturas do Poly Haven (à esquerda só os shaders procedurais; no meio as texturas fotográficas: grão de couro no cinturão, trama de linho na camisa, lã no sobretudo e brim na calça; à direita a sela de couro trabalhado, o cobertor de juta e a barrigueira):

![Texturas](docs/texturas.jpg)

Os seis rostos, de frente e de três quartos:

![Rostos](docs/rostos.jpg)

Andaduras do cavalo (linhas: passo, trote, meio-galope e galope; colunas: quatro momentos do ciclo):

![Andaduras](docs/andaduras.jpg)
