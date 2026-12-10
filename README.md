# Poeira & Pólvora

Jogo **original** de faroeste em mundo aberto feito com **Godot 4.7.2**. Tudo é gerado por código: terreno, cidade, personagens, cavalos, vegetação, céu, efeitos, sons e trilha sonora. O projeto não usa nenhum modelo ou áudio externo; as únicas texturas de fora são fotos de domínio público (CC0) do [ambientCG](https://ambientcg.com): solo (areia, terra rachada, estrada), rocha, madeira, tinta descascada, reboco, alvenaria de arenito e o céu do amanhecer, mais a casca e as folhas da Island Tree 02 do [Poly Haven](https://polyhaven.com) (também CC0), usadas como detalhe por cima das cores do jogo.

> Vale do Escorpião, 1899. Felgron Alexandre, um pistoleiro sem rumo, chega à cidade de Pedra Seca, onde a Gangue Varga aterroriza a região.

## Como rodar

1. Instale o [Godot 4.7.2](https://godotengine.org/download) (versão padrão, não precisa da .NET).
2. Abra o Godot, clique em **Importar** e escolha o arquivo `project.godot` desta pasta.
3. Pressione **F5** para jogar. A primeira importação leva alguns segundos.

O jogo usa o renderizador **Forward+** e precisa de uma placa de vídeo com Vulkan. A qualidade gráfica pode ser trocada no menu de pausa (Esc): Baixa, Média, Alta ou Ultra. A opção Ultra liga SDFGI, TAA e sombras longas.

## Controles

| Ação | Tecla |
|---|---|
| Andar (padrão) / correr (segure Shift; depois de um instante ele dispara) | WASD / Shift |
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
| Legendas (desligadas, só inglês, inglês + português, só português) | L |
| Pausa / menu | Esc |
| Salvar / carregar | F5 / F9 |

## O que tem no jogo

**Abertura**
- Ao começar, uma **cinemática** mostra a chegada de Felgron a Pedra Seca. Ele vem a trote pela estrada do oeste, numa grua que desce enquanto ele se aproxima. Depois vem um travelling baixo ao lado do cavalo, com cascos, poeira e o letreiro da cidade passando, e o nome do lugar aparece na tela. Na entrada ele diminui para o passo, e a câmera passa por cima do ombro, com a rua se abrindo à frente.
- No close do rosto ele vira a cabeça e o tronco para os moradores na calçada. O contraplano, por trás do ombro de quem o observa, mostra o morador olhando de volta e comentando: "Mais um forasteiro...". Num plano geral da rua, ele cruza com uma carroça. Por fim para na frente da cadeia e **desce do cavalo**: firma a mão no arreio, fica de pé no estribo esquerdo, passa a perna por cima da garupa, apoia o pé direito no chão, tira o esquerdo do estribo e se ajeita ao lado do cavalo.
- A cena tem barras de cinema, cortes secos entre os planos e saltos de montagem na rua, como num filme. No fim, a câmera da cena desliza até a câmera do jogo. Espaço, Enter ou E pulam a cinemática.
- O cavalo da cena é conduzido pela mesma física do jogo, então andaduras, cascos e terreno se comportam igual.

**Mundo**
- Mapa de 1,6 × 1,6 km de deserto aberto, com um cânion com rio e, bem longe da cidade, contrafortes laranja e uma serra alta de granito no horizonte. O terreno tem dois níveis de detalhe.
- **Solo com fotos reais**: areia com cascalho, terra vermelha rachada, trilha pedregosa nas estradas e paredão de rocha nas encostas. As fotos entram só como detalhe de claro/escuro e relevo sobre as cores pintadas do jogo, em duas escalas (perto ~3 m, longe ~19 m, girada) para não parecer azulejo. A rocha é projetada nos três eixos, então não estica nas encostas, e as frestas do cascalho escurecem um pouco de perto. Foto: `docs/terreno_fotos.jpg`.
- **Pedras refeitas**: cada pedra é uma elipsoide cortada por 7 a 11 planos de fratura (as lascas planas de pedra quebrada), com camadas de sedimento que recuam em degrau nas juntas, calombos e aspereza fina. A malha guarda a oclusão (base enterrada e frestas mais escuras) e a pátina: a casca antiga fica escura de "verniz do deserto" e as faces lascadas, mais novas, ficam claras; em cima aparecem pontinhos de líquen e poeira assentada. Os matacões usam foto de granito manchado; as pedras soltas, arenito gasto claro. Foto: `docs/pedras.jpg` (cena de prévia `--what=rocks`).
- **Paredes com fotos de verdade**: as tábuas de Pedra Seca, as de Águas Claras (sobrepostas, tábua e mata-junta, assoalho, postes e telhas de tabuinha) e a carroça usam como veio uma foto de madeira gasta pelo tempo, com rachaduras, nós e fibras soltas. Cada tábua mostra um pedaço diferente da foto, então nenhuma se repete ao lado da outra, e o relevo do veio pega a luz de lado. A tinta descasca seguindo uma foto de tinta descascada de verdade (em lascas e ilhas, não em manchas redondas), mais nas zonas castigadas e perto do chão, e por baixo aparece a madeira. A tinta também desbota com o sol: perde cor e fica calcária, umas tábuas mais que outras (o alfaiate, que era roxo forte, virou um lilás acinzentado). De longe a madeira não fica lisa: a junta entre as tábuas nunca fica mais fina que um pixel, cada tábua tem o seu tom e as manchas grandes do veio e os escorridos de chuva continuam aparecendo. O adobe do vilarejo ganhou a foto de um reboco de barro rachado (cor e relevo) em duas escalas, uma delas girada, que se alternam em manchas, então a repetição não aparece; o reboco agora cobre a maior parte da parede e os tijolos aparecem só onde ele caiu, mais perto do chão. Foto: `docs/paredes.jpg` (cena de prévia `--what=walls`, com `--notex` para comparar sem as fotos).
- **Serras distantes e deserto maior** (rodada 16, seguindo a imagem de conceito): os **paredões de arenito saíram do mapa** (as mesas soltas, as mesas do relevo, a muralha da borda e as mesas do horizonte, com os zimbros e o entulho deles) e as montanhas foram **empurradas para longe**: o mapa jogável inteiro agora é deserto aberto, e as serras só começam depois da borda. De perto para longe:
  - **Contrafortes** (a partir de ~800 m do centro): morros grandes e **arredondados** de terra laranja queimada, de 20 a 190 m, com **caneluras de erosão** (sulcos finos descendo as encostas), mais vermelhos nos sulcos e mais claros nas lombadas, faixas de sedimento bem suaves e **moitas escuras salpicadas**. Rocha só aparece onde a encosta é quase a prumo.
  - **Serra alta** (de ~1,3 a 2 km para fora): **picos de granito recortados**, rosado-bege, de 300 a 800 m, com cristas afiadas, fendas escuras e campos de pedra solta nos trechos menos íngremes, que somem na névoa da tarde.
  - A linha onde as serras começam anda em curvas (não é paralela à borda do mapa) e o anel do horizonte tem malha de 12,5 m até 2,2 km (50 m depois disso), com normais suaves; o miolo escondido debaixo do mapa não é desenhado.
  - Onde ficavam as mesas soltas, hoje há só um **amontoado de matacões de granito** no meio do deserto. Os sorteios do mundo continuam iguais, então o resto do cenário (capim, pedras, cactos, árvores) fica no mesmo lugar. Foto: `docs/serras.jpg`.
- **Cactos refeitos** (rodada 16, seguindo a foto de referência):
  - **Saguaros**: tronco **canelado** de verdade (14 costelas com sulco fundo; os braços têm 11), que engorda um pouco no meio e fecha numa **cúpula redonda** na ponta. Os **braços em J** saem na horizontal (às vezes caindo um pouco), fazem a curva e sobem na vertical, com um estrangulamento onde nascem no tronco. Quatro formas: um jovem sem braços e três adultos com 2 a 4 braços, de 2 a 6 m.
  - **Pele no shader**: verde-acinzentado com cristas mais claras e cerosas e sulcos escuros (com sombra de contato), faixas de crescimento, **base lenhosa** cinza-marrom rachada e **coroa de feltro** na ponta. Ao longo de cada crista há uma fila de **aréolas** (tufos de feltro claro) com **espinhos em estrela**, de largura fixa em milímetros; de longe os espinhos viram um véu claro por cima do verde, como no cacto de verdade.
  - Malha cheia até 140 m e uma versão leve até 650 m.
  - **Cactos baixos**: os falsos "arbustos achatados" viraram **palmas** (raquetes ovais achatadas brotando umas das outras, com aréolas em losango e espinhos) e **cactos-barril** (bola canelada de 20 costelas com espinhos grandes avermelhados). Foto: `docs/cactos.jpg` (cena de prévia `--what=cacti`).
- A cidade de **Pedra Seca**: fachadas falsas, varandas de tábuas, saloon com interior (balcão, garrafas, piano, mesas de pôquer e lustres), xerife, armazém, armeiro, médico, funerária, hotel, igreja com campanário, estábulo, caixa d'água, forca, cavalos amarrados, carroças e lampiões.
- **Cataventos** de fazenda nas duas entradas da cidade, no rancho e atrás das casas: torre treliçada com escada e plataforma, roda de pás de chapa galvanizada com ferrugem, leme que vira a roda contra o vento, manivela e vara da bomba subindo e descendo, caixa d'água de aduelas e cocho. A roda tem inércia: acelera nas rajadas, desacelera na calmaria e, quando o vento passa do limite, o leme dobra e tira a roda do vento. O rangido acompanha a velocidade.
- Ferrovia com dormentes, ponte de cavaletes sobre o rio, estação, postes de telégrafo e um **trem a vapor** que passa de tempos em tempos e **para na estação de Pedra Seca**: apita de longe, o agente toca a sineta da plataforma, o sino da locomotiva badala enquanto ela freia (frenagem calculada para os vagões de passageiros pararem na plataforma), os freios guincham nos últimos metros e o vapor escapa ao parar. Parado, o motor fica em marcha lenta; o condutor anuncia a parada e depois chama "todos a bordo", o trem apita e sai acelerando, soltando baforadas grossas. O ritmo do "tchuc-tchuc" e as rodas acompanham a velocidade.
  - **Sons do trem refeitos** (`tools/gen_train_audio.py`, tudo sintetizado): na arrancada cada **baforada da chaminé** toca sozinha, no ritmo das rodas (quatro por volta da roda motriz): "tchff... tchff... tchff", grossa e grave no começo e mais curta conforme acelera; rápido, as baforadas se juntam no som de cruzeiro (com uma mais forte a cada volta, as bielas batendo e o ronco da fornalha). Ao frear o maquinista fecha o vapor: as baforadas param e fica só o rolar. Os vagões fazem o **"ta-tac" nas juntas dos trilhos**, mais rápido quanto maior a velocidade. O **apito tem três tubos** soando juntos, com sopro de vapor, a nota que sobe quando a válvula abre e cai quando fecha, e eco nos morros. O freio solta o ar antes de as sapatas guincharem; as torneiras dos cilindros soltam vapor áspero; parado, ouve-se a **bomba de ar** (tum... tchff), o fogo e a válvula de segurança chiando.
- **Poço Fundo**, vilarejo de adobe na estrada oeste, a uns 470 m da cidade, que continua igual. Tem:
  - capela de Santa Luzia, com espadanha, sino de bronze, contrafortes e porta em arco;
  - poço com sarilho, telhadinho e cocho no meio da praça;
  - Cantina do Poço, com frontão escalonado, mesas na ramada e réstias de pimenta;
  - dez casas de adobe com vigas aparentes, fornos de barro e ramadas;
  - curral com cavalos, moinho e carroça parada;
  - oito aldeões com rotina própria.
- As paredes usam um shader de reboco de barro com caiação que descasca, tijolos de adobe onde o reboco caiu, rachaduras, barra de terra junto ao chão e escorridos.
- **Águas Claras**, cidade nova num vale verde ao sul, junto ao rio, com as montanhas ao fundo. Uma estrada sai da estrada da mina (há uma placa no entroncamento) e desce o vale pela margem do rio. Pedra Seca e Poço Fundo continuam iguais. Tem:
  - uma rua reta e larga de terra batida, com sulcos de roda nas duas mãos e trilha dos cavalos;
  - quatorze prédios de madeira dos dois lados: hotel, saloon, armazém, banco, mercantil, xerife, correio, barbearia, alfaiate, padaria, restaurante, pensão, selaria e ferraria;
  - sobrados de dois andares com varanda embaixo e sacada com balaústres em cima, coberta por um telhado próprio;
  - telhados de telhas de madeira, de duas águas de lado ou com a empena para a rua, e fachadas falsas com cornija sobre cachorros e placa pintada;
  - janelas de guilhotina com quatro vidraças por folha, guarnição, cimalha e peitoril (algumas com venezianas ou grades), portas almofadadas com bandeira de vidro e vitrines com rodapé almofadado nas lojas;
  - um estábulo vermelho com portões em X, palheiro e polia, duas casas com varanda e cerca de ripas, chaminés de tijolo e de ferro;
  - postes de telégrafo com cruzeta, mãos-francesas, quatro isoladores de vidro e fios em catenária ao longo da rua e da estrada até o entroncamento;
  - um catavento num cercado de tábuas altas com fardos de feno e outro na entrada;
  - carroças paradas: uma parelha atrelada com o cocheiro no banco, um carroção de carga com sacos e caixotes e outro de toldo, os dois soltos e com a lança no chão;
  - cavalos amarrados, cochos, barris, caixotes, bancos e lampiões, e doze moradores com rotina própria.
- As tábuas de Águas Claras usam um shader próprio (`siding`) que tem quatro modos:
  - **paredes:** tábuas sobrepostas com sombra sob o lábio, juntas de topo desencontradas, pregos com escorrido de ferrugem e nós;
  - **tábua e mata-junta** para o estábulo e as cercas;
  - **assoalho** gasto no meio, com frestas e pregos;
  - **telhas de madeira** em fiadas desencontradas, com frestas, telhas empenadas ou faltando, limo e líquen.

  Por cima vem o envelhecimento: madeira cinza-prateada pelo sol, escorridos de chuva, respingo de terra junto ao chão e tinta que descasca em tiras ao longo do veio.
- O vale é mais verde. O terreno ganhou um canal de "vale verde": terra clara, capim dourado com manchas verdes e encostas de rocha acinzentada com mato. Há capim alto dourado e verde balançando ao vento.
- As árvores do vale são geradas por código:
  - **choupos e carvalhos:** tronco e galhos em tubos contínuos que se abrem e cedem ao peso, e copas de cartões de folhas. Cada cartão desenha folhas recortadas com nervura, cabinho e cor variada, com luz atravessando por trás e normais infladas para a copa sombrear como um volume;
  - **pinheiros** nas encostas, com galhos em andares e raminhos de agulhas.
- **Carroças** vão e voltam entre a ponta leste de Pedra Seca e Poço Fundo, pela mão direita. Andam a passo dentro dos povoados e a trote na estrada, e fazem uma volta larga nas pontas.
  - Construção: leito de tábuas pintadas com fueiros e ferragens, banco com encosto e estribo, freio de alavanca com sapatas, barril d'água e lampião.
  - Rodas raiadas com aro de ferro, as dianteiras menores. Elas giram conforme a velocidade, e o jogo dianteiro esterça na direção da parelha.
  - Variantes: toldo de lona sobre arcos ou leito aberto com caixotes, sacos e barris.
  - A parelha usa arreio de tração: coalheira acolchoada, cangalhas com bolas de latão, tirantes até os balancins, selote com passadores, retranca em volta da garupa e antolhos.
  - O cocheiro vai sentado segurando as guias, que vão dos passadores até as mãos dele. Ele balança com o banco, olha em volta e de vez em quando sacode as guias.
  - A carroça para quando há alguém na frente. Os cavaleiros andam atrás dela, e o som acompanha a velocidade: rodas no cascalho, rangido da madeira, correntes e cascos.
  - Se o cocheiro é baleado, ele cai do banco e a parelha dispara até cansar.
- Outros lugares: Rancho Monteiro (curral, celeiro, poço), acampamento da gangue (barracas, fogueira, torre de vigia), Mina Esperança, cemitério e o velho mirante.
- Cactos saguaro canelados com braços em J (espalhados, de 2 a 6 m), palmas e cactos-barril, capim seco que balança com o vento, arbustos, árvores mortas, choupos na beira do rio, alguns rolos de capim seco (uns 45 cm) rolando ao vento, poeira no ar e urubus voando em círculos.
- **Capim refeito com fios de verdade**: cada touceira do deserto tem 58 fios finos (de 3 a 6 mm de largura) feitos em geometria, sem recorte. Cada fio afina até a ponta, sai inclinado para fora, se arqueia e se torce um pouco. Há tocos quebrados e cinco hastes altas com espigas de espiguetas alternadas. As cores seguem o deserto: palha no pé, dourado claro na ponta seca e esbranquiçada, uns fios verde-acinzentados ainda vivos e outros mortos e cinzentos. Cada fio tem o seu tom e uma nervura mais clara no meio, e a luz atravessa os fios contra o sol. **Vento**: as rajadas correm pelo campo na direção do vento (dá para ver a onda passando) e cada fio treme do seu jeito. **Pisoteio**: o jogador, o cavalo e o gado perto da câmera entortam o capim para fora e para baixo por onde passam, e ele volta quando saem. Há três variantes de touceira; a variante sai da posição, então o mundo continua igual. O capim alto do vale (Águas Claras) continua em cartões, agora com fios bem mais finos.
- **Rolos de capim seco refeitos**: cada um é um emaranhado vazado de 170 fios finíssimos (3 mm) e curvos que dão voltas em torno da bola, mais 22 talos um pouco mais grossos saindo de pontos diferentes do miolo e centenas de raminhos e espinhos curtos para fora; a luz atravessa um pouco os fios e a sombra no chão sai rendada. São leves (uns 150 g): o vento os empurra pela diferença de velocidade, então vão quase na velocidade do vento rente ao chão (de meio metro a uns 5 m/s, conforme a rajada) e quase param quando o vento cai. Rolam girando na proporção certa ao tamanho, dão pulinhos baixos de vez em quando, bamboleiam de lado (não são bolas perfeitas) e cada um pega o vento do seu jeito, então não andam em fila. Há dois formatos e quatro tamanhos. Foto: `docs/rolos_capim.jpg` (cena de prévia `--what=tumbleweed`).
- **Vento e poeira**: o vento tem rajadas. Nelas o capim deita mais, a poeira no ar engrossa, lençóis de poeira rasteira varrem o chão e o som do vento sobe, com uivos e lufadas vindas de lados diferentes. De tempos em tempos um **redemoinho de poeira** aparece a barlavento, anda serpenteando com o vento (coluna em espiral, mais larga no alto, com saia de poeira girando no chão e chiado próprio) e arrasta as bolas de feno que encontra.

**Gado no pasto e carniça com urubus**
- **Pasto do rancho** (cerca a leste da casa): mourões tortos de cedro com **arame farpado** de quatro fios (as farpas também são modeladas, com ferrugem no galvanizado), escoras em H nos cantos e uma porteira aberta. Dentro há um **bebedouro** redondo de chapa ondulada com água, boia e cano, um **cocho de feno** com o feno saindo pelas grades, uma pedra de sal, **lama pisada** com marcas de casco em volta da água e do cocho e bosta de vaca (fresca e seca). São 12 cabeças, quase todas **holandesas malhadas de preto e branco** (vacas, um touro e bezerros) e uma Hereford.
- **Capim verde dentro da cerca**: o chão do curral continua de terra do deserto, e por cima crescem 5.200 touceiras de capim verde de fios de verdade (sem tapete pintado). Elas são mais cheias no meio e **rapadas e baixas** onde o gado pisa mais (em volta do bebedouro, do cocho, do sal e da porteira). Nas **trilhas** que ligam a porteira, a água, o cocho e o sal, e ao longo da cerca, o capim falta e fica a terra batida. O campo aberto do catavento tem mais 4.200 touceiras verdes.
- **Campo aberto** no prado verde ao norte do rio: um catavento com bebedouro, lama e 10 vacas de chifre comprido, soltas sem cerca.
- **Vacas refeitas** (com fotos de vaca holandesa como referência): corpo de vaca leiteira, fundo e largo no costado, com a garupa alta e quadrada, **ossos do quadril e da ponta da garupa saltados**, espinha marcada, vazio do flanco, sulco atrás do cotovelo, ponta do ombro e cotovelo; costelas aparecendo nas raças magras e a **veia do leite** sinuosa debaixo da barriga. **Úbere grande** com quartos da frente e de trás, preso alto entre as coxas, com o sulco do meio e tetas grossas. **Pernas musculosas**: braço e antebraço largos, joelho grande e chato na frente, coxa larga com a soldra, jarrete com a ponta do osso, boletos, unhas fendidas maiores e unhas de trás. A cabeça ficou mais curta e larga, com bochechas, focinho largo, narinas maiores e olhos maiores. As orelhas são largas e ovais, deitadas para o lado, com franja de pelos. A cauda sai alta e cai rente à traseira, e a vassoura tem 30 tufos compridos que se abrem na ponta. **Pelagem holandesa**: manchas pretas grandes de borda recortada sobre o branco; barriga, canelas e vassoura brancas; lista branca na testa que desce até o focinho; olhos e lados da cara pretos; orelhas pretas com o miolo castanho; focinho rosado com pintas escuras; úbere rosado; pelo curto e brilhante. **Marcas castanhas redondas nos joelhos e jarretes** (pelo gasto de deitar na terra) e lama seca nas quartelas e nos cascos. As outras raças (Hereford, Angus e de chifre comprido) usam o mesmo corpo novo.
- **Comportamento**: as vacas **pastam andando devagar** (você ouve o capim sendo arrancado a cada mordida), mastigam, bebem, comem no cocho, ficam paradas, **deitam** (dobram a frente primeiro; levantam pela traseira, como vaca de verdade), espantam mosca com o rabo, mexem a orelha, sacodem a cabeça e lambem o focinho. Andam no passo de quatro tempos e trotam quando assustadas. O rebanho fica junto, uma não entra na outra e a cerca segura.
- **Mugidos**: cada vaca tem a voz dela (cinco vozes sintetizadas, do touro rouco ao bezerro). A boca abre antes de o som sair. Quando uma muge as outras às vezes respondem, mugem mais de manhã cedo e no fim da tarde, quando se afastam do rebanho, e **bezerro e mãe se chamam**. Também bufam.
- **Reação ao jogador**: olham para você quando chega perto, dão uns passos para longe se você encosta, se assustam com cavalo correndo e **fogem em grupo de um tiro**. Atirar no gado mata a vaca (ela cai de lado) e custa honra.
- **Carniça pelo mapa** (três lugares, cada um no ponto mais plano perto da posição marcada): uma **vaca morta recente** e inchada, com feridas, perto de (-205, 183); uma **aberta pelos urubus**, com o flanco rasgado mostrando a carne, as costelas e o lombo e as **vísceras no chão**, perto de (-385, -97); e uma **ossada antiga**, com vértebras, costelas, bacia, crânio com o chifre caído ao lado, dentes, mandíbula, ossos das pernas espalhados e o couro seco, perto de (567, -336). Em volta há a mancha de sangue (úmida no meio, seca e rachada na borda, com respingos), uma árvore seca onde os urubus pousam e uma **nuvem de moscas** que zumbe quando você chega perto.
- **Urubus** (cabeça vermelha pelada e enrugada, bico de marfim em gancho, penas escuras com a borda clara e as penas de voo prateadas por baixo, que deixam a luz passar): voam em **círculos largos inclinados, balançando** nas térmicas, descem em espiral, planam até o chão, freiam com as asas abertas e pousam. No chão **comem a carniça** (puxam, olham em volta, sacodem a cabeça), **brigam** pelo lugar (abrem as asas e chiam, e o que perde sai pulando), esperam a vez, andam aos pulos, **abrem as asas ao sol** e descansam na árvore seca. Se você chega a pé a menos de uns 24 m (40 m a cavalo ou correndo) ou atira por perto, eles correm, batem as asas e sobem; voltam quando você se afasta. Cada batida de asa e cada chiado tem som.
- **Sons novos** (`tools/gen_animal_audio.py`, tudo sintetizado): mugidos com formantes de boca abrindo e fechando, bufos, capim sendo arrancado, chiado de urubu, batida de asa e o zumbido das moscas em laço.
- Foto: `docs/gado.jpg` e `docs/urubus.jpg` (cenas de prévia `--what=cows`, `--what=vultures` e `--what=carrion`).

**Visual**
- Ciclo de dia e noite com sol, lua, estrelas, via láctea e nuvens. A "hora dourada" do entardecer é mais longa.
- Iluminação com sombras em cascata, SSAO, SSIL, névoa volumétrica e névoa de distância. Na qualidade Ultra entra também a iluminação global SDFGI.
- Shaders procedurais: terreno com sulcos de estrada, madeira envelhecida com tinta descascando, arenito com estratos, água com refração e capim.
- Pós-processamento cinematográfico: tom quente, vinheta, granulação de filme e o filtro sépia do modo Foco.
- Janelas e lampiões se acendem à noite.

**Personagens e cavalos**
- Pessoas e cavalos têm **esqueleto de verdade** (Skeleton3D) e malhas com pesos de pele, geradas por código. As animações são gravadas como clipes do Godot e misturadas por uma AnimationTree.
- Rostos esculpidos por campo de distância, com malha mais densa (120 × 92 pontos): crânio, arco das maçãs do rosto, mandíbula com ângulo marcado, queixo, nariz com dorso, ponta, columela, asas e narinas, lábios com arco do cupido, filtro e sulco do queixo, pálpebras que envolvem o globo do olho e dobra sob a arcada. Olhos com íris e seis tipos de rosto. Nos dois femininos a mandíbula é mais alta e estreita, com ossos mais finos, e afina suavemente até o queixo, sem saliência no encontro dos dois; o sulco entre o lábio e o queixo é mais raso, sem covinhas sob os cantos da boca. Pele com tom avermelhado nas bochechas e no nariz, barba por fazer, sobrancelhas e sujeira.
- Roupas em camadas: camisa (lisa, xadrez ou listrada), calça de brim, sobretudo longo com aba que balança, colete com corrente de relógio, vestido, xale, lenço, bandana, cinturão com balas e coldre, botas com esporas e chapéus de feltro amassados. Tecido, couro e cabelo têm shaders próprios. Os detalhes são todos procedurais:
  - **tecido**: trama, desgaste, poeira perto do chão, sombra no fundo das dobras, respingos de lama na barra, manchas de suor e desbotado de sol no que fica virado para cima (ombros, copa do chapéu);
  - **couro**: arranhões finos e claros, vincos escuros, poeira assentada e brilho de sebo onde é mais usado;
  - **pele**: sardas e pintas, variação de tom e manchas de suor que brilham.
- Animações humanas: quatro jeitos de esperar parado (respirando, mudando o peso, polegares no cinto, braços cruzados), andar, trotar, correr e disparar com o pé apoiado no chão sem deslizar, mirar revólver e rifle (a mão de apoio segura a telha do rifle), recarregar, saltar, cavalgar, encolher-se de medo e quedas para frente e para trás. Por cima delas, uma camada procedural:
- **O jogador parado não vira estátua** (rodada 17): saiu a pose de braços cruzados. Agora ele fica de braços soltos numa espera de 16 s em que tudo mexe: o peso passa de uma perna para a outra (o quadril acompanha e o ombro do outro lado cai), os braços balançam de leve, os dedos abrem e fecham, a mão direita vai descansar no cabo do revólver, depois o polegar esquerdo engancha no cinturão, e a cabeça olha em volta. A cada 2 a 5 s parado ele faz um gesto, sorteado sem repetir os últimos:
  - **olhar o revólver**: tira do coldre, traz para a frente do peito, gira a mão para ver um lado e o outro, a mão esquerda roda o tambor (com os estalos da catraca e as balas que estão de fato no tambor) e guarda de volta;
  - **espantar moscas**: as moscas chegam zumbindo e rodam em volta da cabeça; ele dá um tranco com a cabeça, abana com a direita, depois com a esquerda, dá um tapa no pescoço, e as moscas se espalham e vão embora (cara de irritado);
  - **ajeitar o cinturão** com as duas mãos, **enxugar a testa** (empurra o chapéu para trás e passa o punho; mais comum nas horas quentes do dia), **bater a poeira** da manga e da coxa (sobe uma nuvenzinha), coçar a cabeça, olhar para trás, ajeitar o chapéu, bocejar (mais à noite), tossir e espreguiçar (só depois de muito tempo parado).
  - Se ele mirar, atirar, recarregar, montar ou pular no meio de um gesto, o gesto é largado na hora; olhar o revólver e espreguiçar também param quando ele começa a andar (os outros continuam só nos braços enquanto ele anda). Foto: `docs/gestos_jogador.jpg` (cena de prévia `--what=gest --lk=0 --style=4 --list=s16@1.7,s17@0.6,...`).
  - inclinação da mira, coice da arma e tremor ao levar tiro;
  - a cabeça acompanha pontos de interesse, também a cavalo, quando o tronco gira junto;
  - o corpo se inclina para dentro das curvas, para a frente ao acelerar e para trás ao frear;
  - quando não há nada para olhar, a cabeça dá olhadas rápidas em volta e segura o olhar;
  - depois de correr, o peito e os ombros arfam e o fôlego volta aos poucos.
- **Alvenaria de pedra com foto do ambientCG** (rodada 18): as fundações das casas e lojas, as chaminés, os degraus da igreja, o bocal dos poços, o calçamento e a base do coreto da praça, a parede de pedra da cadeia e as chaminés de Águas Claras usam agora a textura **Bricks 109 A** do [ambientCG](https://ambientcg.com) (CC0): blocos de arenito de tamanhos alternados, com cor, relevo (normal OpenGL), rugosidade e oclusão da própria foto. O shader novo `shaders/masonry.gdshader` projeta a foto nos três eixos no espaço da peça (as fiadas ficam alinhadas com as quinas, sem depender das UVs), começa cada peça num ponto diferente da foto, varia o tom de longe e assenta poeira do deserto nas faces de cima. As lápides do cemitério continuam lisas. Foto: `docs/alvenaria.jpg` (cena de prévia `--what=masonry`).
- **Areia do deserto com foto do ambientCG** (rodada 19): o chão de areia do deserto inteiro trocou a foto de areia com cascalho do Poly Haven (`gravelly_sand`, removida do projeto) pela **Ground 054** do [ambientCG](https://ambientcg.com) (CC0): areia fina e solta, cheia de covinhas e marcas, como chão pisado e varrido pelo vento. Entram a cor (só como variação sobre a paleta do jogo, que continua mandando no tom), o relevo (normal OpenGL), que faz cada covinha pegar a luz de lado, e a oclusão da foto, que escurece o fundo das covinhas de perto. Como a foto nova não tem cascalho, os pedregulhos escuros feitos por ruído voltaram em menor quantidade. A terra vermelha rachada, a estrada e a rocha continuam com as fotos do Poly Haven. Foto: `docs/areia.jpg`.
- **Veio de madeira com foto do ambientCG** (rodada 20): todas as tábuas (Pedra Seca, Águas Claras, assoalhos, varandas, telhados de tabuinha e a carroça) trocaram a foto de madeira rachada do Poly Haven (`rough_wood`, removida do projeto) pela **Wood 099** do [ambientCG](https://ambientcg.com) (CC0): pinho serrado com veio flameado, os anéis em ondas e "chamas". A foto foi girada 90° para o veio correr ao longo da tábua e cada tábua continua pegando um pedaço diferente dela. O mapa de relevo que vem com a textura é quase liso (madeira aplainada), então o relevo usado é tirado do mapa de altura da própria Wood 099: os anéis duros ficam saltados e a parte mole entre eles afundada, como acontece com tábua velha lixada pelo vento e pela areia. A cor da foto continua entrando só como claro/escuro sobre as cores do jogo, e a tinta descascada e o reboco seguem com as fotos do Poly Haven. Foto: `docs/madeira.jpg`.
- **Céu fotografado no amanhecer e no entardecer** (rodada 21): o céu do jogo continua sendo desenhado pelo shader (gradiente, nuvens que andam, estrelas, lua, chuva e tempestade de areia), mas perto do nascer e do pôr do sol ele passa a mostrar a foto HDR **Morning Sky HDRI 008 B** do [ambientCG](https://ambientcg.com) (CC0): céu de manhã cedo com véu de nuvens altas e o clarão dourado no horizonte. A foto é girada a cada quadro para o clarão dela ficar no rumo do sol do jogo (nasce a leste e se põe a oeste, então serve para as duas pontas do dia) e sobe um pouco junto com o sol. Ela começa a aparecer quando o sol ainda está uns 9° abaixo do horizonte (mais escura), fica inteira com o sol baixo e some quando o sol passa de uns 18°, voltando ao céu desenhado do dia. O disco do sol da foto é cortado (quem desenha o sol é o céu do jogo, que bate com a luz e as sombras) e o resto entra com o brilho real da foto (HDR, sem passar por sRGB), então ilumina e reflete na cena como céu de verdade. Com chuva ou areia no ar a foto some e fica o céu carregado do jogo. Foto: `docs/ceu.jpg`.
- **Todas as fotos agora são do ambientCG** (rodada 22): as últimas fotos do Poly Haven saíram do projeto e foram trocadas por materiais do [ambientCG](https://ambientcg.com) (CC0), baixados direto do site:
  - terra vermelha rachada (manchas de terra no deserto e o barro pisoteado dos currais): **Ground 031**, chão seco rachado em placas;
  - estradas e trilhas: **Ground 079 S**, terra batida com cascalho fino;
  - paredões, encostas das serras e entulho de arenito: **Rock 029**, paredão de arenito laranja do deserto;
  - pedregulhos: **Rock 039**, rocha manchada;
  - pedras soltas claras: **Rock 052**, rocha clara em camadas;
  - reboco de barro do adobe (vilarejo): **Plaster 007**, reboco velho e quebrado;
  - tinta descascando nas tábuas pintadas: máscara tirada da **Painted Wood 002** (tábua com tinta verde gasta). A cor da foto marca onde a tinta caiu e a madeira aparece, em lascas compridas ao longo do veio; o shader lê essa máscara (branco = madeira exposta), e a tinta continua com a cor de cada casa.
  Como antes, as fotos entram como claro/escuro e relevo (normal OpenGL) sobre as cores do jogo, então o deserto, as serras e as casas mantêm a paleta. No código, as fotos de solo e rocha são escolhidas pelo papel que fazem (`MF.ground_photo("cliff")`, `"red_dirt"`, `"trail"`, `"boulder"`, `"pale_rock"`), e trocar uma foto é mudar uma linha. Foto: `docs/ambientcg.jpg`.
- **Alvenaria de pedra irregular** (rodada 23): a alvenaria das fundações, chaminés, degraus, poços, calçamento e base do coreto, parede da cadeia e chaminés de Águas Claras trocou os blocos retos de arenito (Bricks 109 A, removida do projeto) pela **Bricks 084** do [ambientCG](https://ambientcg.com) (CC0): pedras de arenito amarelado de tamanhos e alturas desencontrados, assentadas com rejunte largo e claro, como as construções de pedra do oeste feitas com o que se achava por perto. Entram cor, relevo (normal OpenGL), rugosidade e oclusão. A foto é duas vezes mais larga que alta, e o shader `masonry.gdshader` ganhou o parâmetro `aspect` para não esticar as pedras; na escala usada, elas têm de 10 a 25 cm de altura. Foto: `docs/alvenaria.jpg` (refeita).
- **Casca e folhas de árvore fotografadas** (rodada 24): as árvores trocaram a casca feita de ruído e as folhas desenhadas pelo shader pelas fotos do modelo **Island Tree 02** do [Poly Haven](https://polyhaven.com/a/island_tree_02) (CC0, escaneado por Rob Tuytel), baixadas direto do site em 1k:
  - **casca** (a textura de galhos do modelo, que repete sem emenda): cor, relevo (normal OpenGL), rugosidade e oclusão, projetadas nos três eixos para as fendas correrem ao longo do tronco sem esticar nos galhos finos. Vale para os choupos, carvalhos e pinheiros de Águas Claras, os choupos da beira do rio e as árvores mortas do deserto (essas num cinza de madeira queimada de sol). A cor da foto é dividida pela média dela, então cada árvore mantém o tom que tinha;
  - **folhas**: o atlas com 8 folhas fotografadas. Cada cartão da copa continua com uma grade de folhas giradas ao acaso, mas cada folha agora é uma das 8 fotos, com o contorno recortado pela máscara da foto (bordas mordidas e tortas), as nervuras e manchas, o relevo e a rugosidade. A cor da copa continua vindo da paleta de cada árvore (choupo verde-claro, carvalho escuro, umas folhas secas), com o claro/escuro e parte do matiz da foto por cima. O atlas é lido com gradientes calculados a partir da grade contínua, para o mipmap não piscar na borda das células, e a cor da foto foi estendida para fora das folhas para não aparecer contorno preto de longe.
  
  O tronco grande do modelo (a imagem com os pedaços de tronco desembrulhados) não foi usado: ele só serve na malha do próprio modelo, e as árvores do jogo são geradas por código. As agulhas dos pinheiros e as copas em bolo dos choupos do rio continuam como antes. Foto: `docs/arvores.jpg` (cena de prévia `--what=trees`).
- **Caminhada refeita, sem "pulinhos"**: antes o quadril subia e descia 14 cm andando e 25 a 37 cm correndo, caindo de uma vez a cada passo (parecia que o personagem saltitava). Agora a altura do quadril é uma curva lisa calculada para cada andadura: 5 cm andando, 8 cm no passo rápido, 2 cm no trote e 9 cm correndo. O pé toca o chão pouco à frente do corpo e o resto do apoio fica para trás, onde o calcanhar sobe e a ponta empurra; a ponta do pé de trás pode sair do chão um pouco antes, como no impulso de verdade. Os braços são um pêndulo: o ombro vai junto, o cotovelo dobra na ida e abre na volta, e o punho vem atrasado. O peito assenta logo depois de cada toque do pé.
- **O pistoleiro anda por padrão** (passo firme, 1,85 m/s), como num faroeste: segurando Shift ele corre e, depois de um instante correndo e com fôlego, abre em disparada; Ctrl anda devagar. Antes o padrão era um trote de corrida.
- Duas animações novas:
  - **descer do cavalo**: estribo esquerdo, perna por cima da garupa e pés no chão. É usada no jogo quando o cavalo está parado e na abertura;
  - **cocheiro sentado** com as guias nas mãos.
- O cavalo tem anatomia de cavalo: cernelha, garupa, escápula, cotovelo, joelho, jarrete, canela com tendões, boleto, quartela e casco, crina, topete e cauda em mechas, pelagens baias com canelas pretas, meias brancas, listra na cara e tordilho.
- Andaduras com a sequência real dos cascos: **passo** em quatro tempos (lateral), **trote** em pares diagonais, **meio-galope** em três tempos e **galope** em quatro tempos com fase de suspensão. Cada casco apoiado fica parado no chão (cinemática inversa), o corpo sobe e desce, o pescoço acompanha o ritmo e a cauda se levanta na velocidade. Parado, ele descansa uma pata traseira, mexe as orelhas, espanta moscas e pasta.
- Arreio de tração para os cavalos de carroça. A malha é skinnada junto com o corpo, então tudo acompanha o andar.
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
- **Bússola redonda com mapa** no canto inferior esquerdo: o mapa do vale em tom de papel envelhecido gira com a câmera, com N, L, S e O na borda (o N em vermelho), cone de visão, seta mostrando para onde o personagem está virado, as plantas dos prédios da cidade, pontos para moradores (azul para a lei, vermelho para inimigos) e para o seu cavalo, e o losango do objetivo ou do destino marcado (na borda, com a distância, quando está longe).
- Acima dela, **anéis de Vida, Fôlego e Foco** (e do cavalo, montado) que se esvaziam como relógios. Mapa grande com relevo (M), legendas e notificações.

**Vida no Velho Oeste: Pedra Seca viva**
- **Todos os prédios da rua têm interior** e uma **porta de verdade**. A porta gira na dobradiça quando você ou um morador chega perto, range ao abrir e bate ao fechar. O saloon tem portas vaivém que balançam e voltam com mola. Fora do horário a loja fica trancada: a porta não abre, a maçaneta chacoalha e aparece "Fechado (abre às 8h)".
- Os interiores são mobiliados e iluminados, com papel de parede, rodapé, cornija e lampiões. À noite acendem lustres e velas; de dia entra a claridade das janelas.
  - **Saloon**: balcão com banquetas, prateleira de garrafas e espelho, mesas de pôquer, de jantar e de bebida, piano, cozinha com fogão, escada e quartos em cima.
  - **Hotel Estrela**: recepção com quadro de chaves e sofás, e três quartos no andar de cima com cama, lavatório, guarda-roupa, banheira e escrivaninha.
  - **Banco**: guichês gradeados, cofre e mesa do gerente.
  - **Barbearia**: cadeira reclinável, espelho, pia e poste listrado.
  - **Xerife e cadeia**: mesa, quadro de procurados, armário de rifles e celas com catre (há um preso lá dentro).
  - **Armazém geral** e **mercearia**: prateleiras cheias de latas, potes, sacos, caixas e barris.
  - **Armas & Munição**: vitrines e bancada do armeiro.
  - **Ferreiro**: forja com brasa que tremula, bigorna e ferraduras.
  - **Correio & telégrafo**: escaninhos de cartas, mesa de triagem e aparelho do telégrafo.
  - **Médico**: maca, armário de remédios e mesa do doutor.
  - **Funerária**: caixões prontos e bancada.
  - **Pensão Dona Rosa**: mesas compridas de refeição, cozinha e quatro camas em cima.
  - **Alfaiate** e **jornal**, este com a prensa.
  - **Igreja**: quarenta e dois lugares nos bancos, altar, vitrais coloridos que brilham com o sol e **sino que toca sozinho** às 6h, ao meio-dia e às 18h (e chama para a missa às 9h).
- **Moradores com nome, profissão, casa, voz e agenda**: são 26 trabalhadores e 14 moradores em Pedra Seca, além dos 3 ajudantes do xerife. Entre os trabalhadores estão o barman, a garçonete, o cozinheiro, o pianista, o barbeiro, a recepcionista, a arrumadeira, o agente do correio, o telegrafista, o carteiro, o padre, o gerente e a caixa do banco, o vigia, o ferreiro, o armeiro, a dona da pensão, a costureira, o editor e o tipógrafo do jornal, a dona da mercearia e o agente funerário. Os comerciantes que já existiam (Xerife Rocha, Seu Joaquim, Dona Inês, Dr. Amaral e Lola) também seguem a rotina.
- **Ciclo de 24 horas**:
  - de manhã cada um acorda em casa, toma café na pensão e vai trabalhar, e as lojas abrem;
  - à tarde a rua fica cheia de gente fazendo compras, indo ao banco, ao correio, ao barbeiro ou à igreja;
  - à noite o saloon lota com pôquer, jantar e bebida, e os moradores voltam para casa;
  - de madrugada a rua fica vazia e só os vigias andam, com lampião na mão.
- Os moradores andam pelas calçadas, passam pelos vãos entre os prédios até as casas de trás, abrem as portas, entram e ocupam um lugar.
- **Atividades com animação própria** (vinte no total): sentar, comer com garfo, jogar cartas, beber, rezar, apoiar-se no balcão, limpar o balcão com pano, mexer a panela, cortar cabelo com tesoura e pente, martelar, varrer, deitar, conversar, rir, tocar piano, escrever, reclinar na cadeira do barbeiro, separar cartas, trabalhar na mesa e ficar de pé. Cada atividade tem o objeto na mão.
- **O mundo continua sem você**: quem está longe pula direto para onde deveria estar, então a cidade está sempre na hora certa. Dormir no hotel avança o relógio e a cidade se reorganiza.
- **Vozes em inglês americano**: 118 falas gravadas em seis vozes (três masculinas e três femininas), com a tradução na legenda. Há cumprimentos por hora do dia, falas de cada profissão, as conversas entre moradores, os pedidos e brindes das mesas do saloon e os cavaleiros na estrada. Quem ouve às vezes **ri** da piada.
- **Sons da cidade**:
  - passos;
  - portas rangendo e batendo;
  - sino de bronze da igreja;
  - piano do saloon, que só toca com o pianista sentado nele;
  - burburinho do saloon, que cresce com a casa cheia, com risadas e copos tilintando;
  - cavalos, carroças e vento.
- Dentro dos prédios os sons ganham **eco de sala** e o vento lá fora fica abafado.
- **Serviços**: fale (E) com os moradores. O barbeiro corta o cabelo e faz a barba. O hotel aluga quarto para dormir até as 7h com a saúde cheia. A pensão e o saloon servem refeição e café. Na igreja dá para rezar e doar (honra). O correio mostra os telegramas do dia, o jornal as manchetes, o ferreiro ferra o cavalo e a mercearia vende comida.
- **Clima dinâmico**: na maior parte do tempo o céu fica limpo. Às vezes vêm nuvens carregadas, chuva de verão (gotas, respingos no chão, chiado e chuva no telhado quando você está dentro), **tempestade** com relâmpagos e trovões que chegam com atraso conforme a distância, ou **tempestade de areia**, que fecha o horizonte em pardo e enche o ar de poeira. Com chuva ou areia, quem estava na rua procura abrigo.
- **Praça da Concórdia**, no fim da rua: coreto octogonal com guarda-corpo rendado, telhado vermelho e lanterna, calçamento de pedra, bancos onde os moradores sentam para conversar, canteiros floridos, árvores, bebedouro e postes de luz.
- **Plantações no Rancho Monteiro**: milharal e trigal em fileiras sobre a terra arada, cercados, com espantalho. Os vaqueiros cuidam das plantações.

**Caminhada natural e jogo mais leve**
- **Passada nova**: a perna que sai do chão dobra o joelho e levanta o calcanhar logo atrás, passa baixa por baixo do corpo e estica antes do calcanhar tocar o chão. O pé sai e chega na mesma velocidade do apoio, então não "dispara" nem freia de repente, e os dedos dobram e voltam de forma contínua.
- **Seis andaduras** que se misturam conforme a velocidade: passeio (0,85 m/s), caminhada (1,5), passo apressado (2,2), trote (3,6), corrida (5,6) e disparada (7,4). Andar devagar encurta a passada em vez de deslizar os pés; o andar do jogador (tecla de andar) e o andar mirando usam só passadas de caminhada, sem misturar com corrida.
- **Moradores andam com suavidade**: aceleram ao sair e freiam antes de parar, arredondam as esquinas da rota, diminuem o passo enquanto viram o corpo e cada um tem o seu ritmo, um pouco mais rápido ou mais lento. O jogador também acelera e freia de forma natural.
- **Otimizações**:
  - as animações rodam a cada quadro perto da câmera e menos vezes longe ou atrás dela, com os personagens espalhados entre quadros diferentes;
  - pessoas muito distantes deixam de ser desenhadas;
  - moradores parados não rodam a física de colisão;
  - lampiões e luzes de interior somem suavemente com a distância, e as sombras deles acabam antes;
  - a busca por objetos interativos, a checagem de portas, a verificação de quem está na frente de cavaleiros e carroças e a do eco de sala rodam poucas vezes por segundo, não mais a cada quadro;
  - listas de cataventos e chamas ficam guardadas em vez de serem procuradas a cada quadro;
  - cerca de 70% menos cactos no mapa (menos desenho, menos sombra e menos colisão) e só 4 bolas de feno com física, em vez de 12;
  - a árvore de animação de pessoas e cavalos só recebe um parâmetro quando ele muda, com os caminhos já prontos (antes eram dezenas de textos montados e enviados por personagem a cada quadro);
  - bichos e moradores a mais de 70 a 90 m do jogador, só passeando ou parados, pensam e andam a cada 3 passos de física (com passo 3 vezes maior); fugindo, caçando ou lutando seguem a cada passo. Os bichos de longe também animam menos vezes, e a trança só balança perto da câmera;
  - medido sem tela no Godot 4.7.2 (`--perf`): a lógica caiu de cerca de 6,7 para 5,6 ms por quadro e os corpos físicos ativos de 70 para 53.

**Sons mais reais e volume equilibrado**
- **Tiros refeitos**: estalo da onda de choque, estampido seco, corpo grave, as fachadas da rua devolvendo o som em milissegundos e o estrondo rolando pelo vale, com ecos abafados vindos dos morros. O rifle é mais grave e ecoa mais longe que o revólver. São três gravações de cada, sorteadas a cada disparo.
- **Passos de verdade**: calcanhar e ponta da bota separados, com o cascalho rangendo na terra ou a batida oca nas tábuas das calçadas, varandas e assoalhos (o jogo escolhe pelo chão). Correndo, a pisada fica mais pesada. Há cinco variações de cada, e as esporas do Felgron tilintam de leve.
- **No compasso dos pés**: o som sai quando o pé toca o chão na animação, para o jogador e para os moradores. Antes o ritmo era fixo e, andando, saía só metade dos passos.
- **Vento natural**: ruído largo e grave com rajadas lentas que abrem o agudo da areia e do mato, sem o assobio artificial. Na ventania entra o zunido nas quinas das casas, mais baixo. As lufadas passam de um lado ao outro.
- **Volume corrigido**: cada som tem seu nível e seu alcance próprios. Os sons pequenos (passos, cão do revólver, estojos) só são ouvidos de perto, e nada passa de 0 dB perto da câmera (antes subia até +3 dB). O canal principal tem compressor e limitador, então tiros perto, trovões e vários sons juntos não estouram. Vozes e vento ficaram mais baixos.

**Pelagens reais e pelo detalhado nos cavalos**
- **17 pelagens de verdade**, sorteadas com a frequência de um rebanho real (castanhos e alazões são os mais comuns):
  - castanho, castanho escuro, alazão, alazão tostado, alazão de crina lavada e preto;
  - tordilho rodado (cinza com a rede de rodelas escuras) e tordilho claro, quase branco;
  - baio, palomino (dourado de crina e cauda claras), gateado e lobuno;
  - rosilho e rosilho azulego (pelos brancos misturados na cor de base, sem chegar à cabeça);
  - pampa castanho, pampa alazão e pampa preto (manchas brancas grandes de bordas firmes).
- **Marcas naturais**: castanhos, baios e gateados têm crina, cauda e canelas pretas. Gateados e lobunos têm a **lista de mula** no lombo e listras nas pernas. A barriga é um pouco mais clara que o dorso. Meias brancas e estrela ou frente aberta aparecem em parte dos cavalos (os tordilhos não têm). Cada animal varia um pouco de brilho, então dois da mesma pelagem não são idênticos.
- **Textura de pelo**: a pele usa uma textura de 16 mil fios curtos penteados no sentido do corpo (`textures/horse_hair.png`, gerada por `tools/gen_horse_hair.py`). Cada fio muda um pouco o tom, o relevo e o brilho, então o pelo reflete a luz em faixas e não parece plástico. De longe a textura se suaviza sozinha, sem cintilar.
- **Cavalos da cidade com pelagens diferentes**: os cavalos amarrados nos palanques, os dos cavaleiros da estrada e as parelhas das carroças ganham pelagens variadas (os dois de uma parelha são da mesma cor). O mapa e as posições da cidade continuam iguais.

**Anca, esqueleto traseiro e cauda do cavalo**
- **Pernas de trás no lugar certo**: o quadril foi para o terço de trás da garupa, a soldra fica à frente na altura da barriga e o jarrete fica atrás, quase embaixo da ponta da nádega. Parado, o casco de trás pisa sob a anca, e não mais sob a barriga. No meio-galope e no galope os posteriores pisam mais à frente, como num cavalo de verdade.
- **Anca musculosa**: a parte de trás da coxa ficou bem mais cheia e desce da nádega até a perna, sem o vão que deixava a garupa pequena e redonda. Esses músculos acompanham em parte a bacia, então a garupa não "salta" quando a perna estica para trás e não forma bolsa quando a perna dobra. A transição na soldra ficou mais suave, sem pinçar no galope.
- **Cauda longa**: a raiz da cauda continua a linha da garupa e os fios descem até perto dos boletos, com sete mechas mais cheias, levemente onduladas e de pontas desfiadas. No galope o sabugo sobe e os fios caem para trás, em vez de ficarem retos como uma tábua.
- **Pelagem com brilho de cetim**: o reflexo agora corre de lado aos fios (reflexo anisotrópico calculado na direção do pelo), e o pelo ficou menos lustroso, sem a cara de plástico. O relevo dos fios ficou mais forte. Parte dos cavalos de cor sólida mostra rodelas brilhantes discretas de pelo de verão.

**Peças de base para um personagem esqueleto (o personagem em si ainda não está no jogo)**
- **Dedos e mandíbula no rig humano**: o esqueleto de animação ganhou um osso de mandíbula e duas falanges do indicador em cada mão. Os dedos fecham junto com a mão, e o indicador pode apontar sozinho. As pessoas atuais não mudam de aparência.
- **Opções novas nas malhas**: o corpo aceita a opção `skeleton` (sem pescoço, camisa nem mãos de pele) e um lenço próprio para ela. O sobretudo abre um pouco no peito quando essa opção está ligada. A criação das malhas ficou num método separado (`_build_meshes`), que outro modelo pode substituir.
- **Couro mais fosco**: o shader de couro tem o ajuste `matte`, que tira o brilho de plástico de casacos gastos.
- **Sons e falas já gerados**: chocalhar de ossos, bater de dentes e assobio (`tools/gen_skeleton_sfx.py`), 22 falas em inglês com voz grave e eco (`skel_*`) e um arquivo de sincronia labial por volume (`audio/voice/lipsync.json`, feito pelo `tools/gen_voices.py`). O jogo ainda não usa essas falas.
- **Piano do saloon**: `TownLife.piano_on` indica se o piano está tocando.

**Personagens vivos: rosto, gestos, vozes e comportamento**

![Expressões: neutro, feliz, rindo, triste, bravo, com medo, surpreso e preocupado](docs/expressoes.jpg)

- **Rosto animado**: a cabeça tem 11 formas de expressão (piscar cada olho, sorriso, boca triste, sobrancelhas erguidas, bravas ou tristes, bico, olhos arregalados, olhos apertados e nariz franzido), mandíbula com osso próprio, dentes e uma boca que abre de verdade, escura por dentro. Os olhos têm ossos e procuram o que a pessoa olha, com pequenos saltos (sacadas). As piscadas são naturais: às vezes duplas, mais frequentes quando a pessoa fala ou tem medo, e a pálpebra desce junto quando o olhar vai para baixo.
- **Emoções**: neutro, feliz, rindo, triste, bravo, com medo, surpreso, preocupado, desconfiado e cansado. Cada emoção muda o rosto e também o corpo (ombros caídos na tristeza, peito estufado na raiva, tremor no medo, sacudidas na risada).
- **Sincronia labial**: cada fala gravada tem um envelope de volume e de timbre (30 quadros por segundo). A boca abre com o volume e muda de forma com o som (mais aberta nas vogais abertas, em bico no "u" e no "o"). Quem fala mexe as mãos e a cabeça, e o rosto mostra a emoção da frase. Quem escuta pega a emoção da conversa e às vezes concorda com a cabeça.

![Gestos: fumar, café, mãos na cintura, acenar e apontar; mãos juntas, coçar a cabeça, susto, mãos ao alto e bocejo](docs/gestos.jpg)

- **Gestos novos**: acenar, apontar, braços bravos, desconfiar, olhar em volta, bater palmas, mãos ao alto, fumar (com cigarro aceso e baforadas de fumaça), tomar café (com caneca esmaltada), tristeza, dar de ombros, dançar, bêbado (com garrafa), susto e preso (mãos juntas nas costas). Também gestos únicos: sentar, levantar, deitar, acordar, sacar e guardar a arma, tirar o chapéu, montar, coçar a cabeça, olhar para trás, levar susto, tossir, bocejar, espreguiçar, tropeçar e acenar com a cabeça.
- **Comportamento de cada morador** (`npc_mind.gd`): cada um tem coragem, simpatia e temperamento próprios, tirados do nome (o mesmo morador é sempre o mesmo).
  - **Manias**: os fumantes acendem um cigarro, outros tomam café de manhã, tossem, bocejam de madrugada, se espreguiçam, coçam a cabeça, olham em volta ou tiram o chapéu.
  - **Reações ao jogador**: cumprimentam quando você chega perto (tirando o chapéu, acenando ou com a cabeça), e a fala muda com a sua honra (herói, bandido) e se você é procurado. Sob a mira, levantam as mãos, pedem para não atirar e fogem se a mira continua. Estranham quem anda com a arma na mão, ficam desconfiados se você os encara e reclamam (e tropeçam) se você esbarra correndo.
  - **Perigo**: um tiro por perto (de qualquer um) dá susto e medo. Os medrosos fogem, os valentes correm até o xerife ou um ajudante, pedem ajuda e apontam, e o homem da lei responde e vai ver o que houve. Quem vê um corpo caído fica triste ou com medo e comenta. Dentro de casa, as pessoas se encolhem onde estão.
  - **Comentários do dia**: perto do jogador, os moradores falam da chuva, da tempestade, da poeira, do calor, do trem que chegou, da madrugada, de manhã cedo e do tiroteio de mais cedo, ou dão dicas sobre a cidade.
- **Profissões novas em Pedra Seca**: cavalariço (escova e alimenta o cavalo por $1), dois viajantes, um vaqueiro, um fazendeiro, um jogador de pôquer (aposte $5 numa mão; ele ri quando ganha e fecha a cara quando perde) e um **batedor de carteiras**. Ele cumprimenta, esbarra, leva um pouco do seu dinheiro e foge rindo. Alcance-o e aperte E para pegar o dinheiro de volta. Eles se somam a xerife, ajudantes, garçonete, cozinheiro, barman, pianista, barbeiro, médico, padre, banqueiros, comerciantes, ferreiro, armeiro e os outros moradores.

- **Ajudantes do xerife contra o ladrão**: quando o batedor de carteiras rouba você, o ajudante mais perto grita "Stop, thief!" e corre atrás dele. Quando o ladrão para de correr, o ajudante o alcança, ele levanta as mãos e devolve o dinheiro. Depois o ajudante **escolta o preso até a delegacia**: o ladrão vai na frente com as mãos juntas nas costas e a cabeça baixa, e o ajudante segue logo atrás, de olho nele. Na porta, o ajudante **entra na delegacia junto com o preso**: os dois passam pela porta, o ladrão vai sentar na cela vazia, ao lado da do preso Rusty, e o ajudante para em frente às grades, de olho nele. Quando o ladrão senta, o ajudante fecha a portinhola de ferro (som da grade), passa o trinco, acena com a cabeça e diz "In you go. The judge will see you in the morning.". Depois volta para a rua e retoma a ronda. O ladrão passa as próximas horas na cela. As duas celas agora têm portinholas com dobradiças, trinco e cadeado de latão. Preso, ele não cumprimenta ninguém e os moradores não puxam conversa com ele. Você também pode pegá-lo antes (E).

![O ladrão preso, com as mãos nas costas](docs/preso.jpg)
- **Moradores que chegam e vão embora a cavalo** (`town_rider.gd`): o vaqueiro Dusty Reyes, o fazendeiro Amos Pickett e o rancheiro Wade Calloway moram fora da cidade. De manhã chegam pela estrada a trote, entram na rua a passo, encostam num palanque livre e **descem do cavalo** (o mesmo movimento do jogador: mão no arreio, estribo esquerdo, perna por cima da garupa). O cavalo fica amarrado enquanto eles seguem a agenda a pé. Na hora de voltar, saem de onde estão, andam até o cavalo, **montam** pelo estribo esquerdo, saem a passo e pegam a estrada a trote. Se forem derrubados da sela, o cavalo foge sozinho. Longe do jogador a viagem acontece de uma vez, sem gastar processamento.

![Montando no cavalo pelo lado esquerdo (da direita para a esquerda): de pé ao lado, pé no estribo, de pé no estribo, perna por cima da garupa e sentado](docs/montar.jpg)

![Idades, bigodes, cicatrizes e trança](docs/idades_barbas.jpg)

- **Aparência**: cada pessoa tem uma idade. Com ela vêm rugas na testa, pés de galinha, bigode chinês, bolsas sob os olhos, marcas entre as sobrancelhas, pescoço mais frouxo e cabelos, sobrancelhas e barba por fazer ficando brancos aos poucos. Os mais velhos andam curvados e mais devagar. Alguns têm uma **cicatriz** antiga (na bochecha, na sobrancelha ou no queixo, com marcas de pontos), e os bandidos têm mais. Os homens têm barba cheia, bigode, cavanhaque, costeletas largas ou bigode de guidão. Os corpos podem ser normais, robustos (com barriga) ou magros, com alturas diferentes. A barba por fazer ficou mais escura, com a sombra azulada sob a pele.
- **Física**: parte das mulheres usa **trança**, que balança com uma mola ao andar, correr e virar e não entra nas costas. As abas do sobretudo e as saias balançam com as pernas e com o andar. A barba acompanha a mandíbula quando a pessoa fala. Um esbarrão empurra o morador.
- **Dublagem em inglês**: 273 falas com 9 vozes diferentes (5 masculinas e 4 femininas, feitas com flite, festival e pico e tratadas com sox). Cada morador tem a voz e o tom dele. As conversas entre moradores agora contam histórias, reclamam, discutem, fazem piadas e dão notícias tristes, com três ou quatro falas cada. A **legenda em português é opcional** (tecla L ou menu de pausa): desligada, só inglês, inglês com a tradução ou só português.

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
                       wagon_npc.gd e wagon_model.gd (carroças e parelhas),
                       animal.gd e os modelos procedurais
  systems/intro_cinematic.gd  cinemática de abertura (planos, letreiro, descida do cavalo)
  systems/town_life.gd lugares, moradores, agendas de 24 h, sino da igreja e sons do saloon
  systems/voices.gd    falas gravadas em inglês (balão, legenda com tradução, sincronia labial)
  actors/npc_mind.gd   personalidade, manias e reações dos moradores (jogador, tiros, corpos, ladrão)
  actors/town_rider.gd moradores que vêm a cavalo: chegam, desmontam no palanque, montam e partem
  world/interiors.gd   móveis, luzes e postos de trabalho de cada prédio
  world/door.gd        portas que abrem e fecham (e trancam fora do horário)
  world/weather.gd     clima: chuva, tempestade com raios, tempestade de areia
  actors/hand_props.gd objetos de mão das atividades (garfo, copo, cartas, pano...)
  world/village.gd     vilarejo de Poço Fundo (capela, poço, cantina, casas de adobe)
  world/valley_town.gd cidade de Águas Claras (sobrados, telégrafo, cercas, carroças, vegetação)
  world/tree_gen.gd    árvores procedurais (choupo, carvalho, pinheiro)
  actors/weapons/      gun_model.gd: revólver e rifle com peças móveis e estojos
  actors/rig/          esqueleto e animações (rig.gd, human_rig.gd, horse_rig.gd),
                       malhas com pesos de pele (skin_mesh.gd, human_mesh.gd,
                       head_gen.gd, horse_mesh.gd), face_rig.gd (formas do rosto,
                       mandíbula e olhos), gesture_rig.gd (gestos em laço e de uma vez)
  actors/rig/loft.gd   malhas por seções (corpo, cabeça, tubos, folhas) usadas pelo gado e pelos urubus
  actors/cow_model.gd  vaca, touro e bezerro (três raças), animação, morte e flanco aberto
  actors/cow.gd        comportamento de cada cabeça (pastar, beber, deitar, mugir, fugir)
  actors/herd.gd       rebanho: pasto, água, cocho, espaçamento, alarme e respostas aos mugidos
  world/ranching.gd    pasto cercado do rancho e campo aberto com catavento
  actors/vulture_model.gd urubu (asas que dobram, penas de voo, pernas) e poses
  actors/vulture.gd    comportamento do urubu (voo em círculos, pouso, comer, briga, fuga)
  world/carrion_site.gd vacas mortas, ossada, sangue, moscas e os urubus de cada lugar
  tools/preview.gd     cena de prévia para ver personagens, cavalos e animações
  ui/hud.gd            interface, mapa, menus e tela de título
shaders/               terreno, céu, rocha, madeira, água, capim, folhagem e pós-processamento
shaders/char/          pele (com rugas e cicatriz), olhos, dentes, boca, cabelo, tecido, couro e pelagem de cavalo
                       (horse_coat: castanho, tordilho rodado, rosilho, lista de mula, pampa)
textures/horse_hair.png textura de pelo de cavalo (tom, relevo, fio e brilho)
textures/ground/       fotos CC0 do ambientCG (1k, cor + NormalGL): Ground054 (areia, com oclusão),
                       Ground031 (terra rachada), Ground079S (estrada), Rock029 (paredão),
                       Rock039 (pedregulhos), Rock052 (pedras claras)
textures/walls/        fotos CC0 do ambientCG: Wood099 (veio, girada 90°, relevo tirado do mapa de altura),
                       Plaster007 (reboco do adobe), PaintedWood002 (máscara de tinta descascada tirada da cor)
textures/sky/          MorningSkyHDRI008B_1K_HDR.exr (ambientCG, CC0): céu do amanhecer/entardecer
textures/stone/        foto CC0 do ambientCG (1k, 2:1): Bricks084 (cor, NormalGL, rugosidade, oclusão)
textures/trees/        Island Tree 02 do Poly Haven (CC0): casca (cor, NormalGL, rugosidade, oclusão) e
                       atlas de 8 folhas (cor + recorte; NormalGL + rugosidade)
shaders/ground_detail.gdshaderinc  usa as fotos como detalhe sobre a paleta (relevo em espaço de mundo, triplanar)
shaders/weapons/       aço oxidado, cementado, latão, nogueira e chumbo das armas
shaders/galvanized.gdshader  chapa galvanizada com ferrugem (cataventos)
shaders/masonry.gdshader alvenaria de arenito (Bricks 084, triplanar no espaço da peça, poeira)
shaders/adobe.gdshader reboco de barro, caiação e tijolos de adobe (vilarejo)
shaders/siding.gdshader tábuas, assoalho e telhas de madeira envelhecidas (Águas Claras)
shaders/grass_blades.gdshader capim de fios (cores, vento em rajadas, pisoteio)
shaders/char/cow_coat.gdshader pelo do gado (manchas, fios, brilho, poeira, lama, pele nua)
shaders/char/feather.gdshader penas e pele nua do urubu
shaders/carrion.gdshader osso, carne e couro seco; shaders/blood_stain.gdshader mancha de sangue;
                       shaders/mud.gdshader lama pisada com marcas de casco
shaders/leaves.gdshader folhas e agulhas recortadas em cartões, com vento
audio/                 sons gerados por tools/gen_audio.py
tools/gen_audio.py     sintetizador dos efeitos e da trilha original (Python + NumPy)
tools/gen_audio_real.py tiros, passos (terra e madeira), esporas e vento refeitos com filtros causais
tools/gen_horse_hair.py gera a textura de pelo de cavalo (16 mil fios, emenda sem costura)
tools/gen_skeleton_sfx.py sons de ossos chocalhando, dentes batendo e assobio
tools/gen_animal_audio.py mugidos, bufos, capim arrancado, urubus, asas e moscas
tools/gen_voices.py    falas em inglês: síntese de voz offline (flite, festival, pico) + sox
audio/voice/           as falas (.ogg) e lines.json (texto em inglês e tradução)
```

Para regenerar os sons, rode `python3 tools/gen_audio.py` (só os sons novos da cidade: `--new`; só tiros, passos e vento: `python3 tools/gen_audio_real.py`, ou com nomes, por exemplo `python3 tools/gen_audio_real.py rifle step_wood`). Para regenerar as falas, instale `flite`, `festival` (com `festvox-us-slt-hts` e `festvox-kdlpc16k`), `libttspico-utils` e `sox` e rode `python3 tools/gen_voices.py`.

## Opções de teste (linha de comando)

```bash
godot --path . -- --autostart --time=18.5 --stage=1 --at=420,-380,-45 --mount --quality=3
```

- `--autostart`: pula a tela de título (e a cinemática).
- `--intro`: com `--autostart`, começa pela cinemática de abertura. `--intro-log` imprime o plano e a posição do cavalo a cada segundo.
- `--time=H`: define a hora do dia.
- `--stage=N`: pula para a etapa N da história.
- `--at=x,z[,yaw[,pitch]]`: posiciona o jogador (Águas Claras fica em `--at=91,449,162`, na entrada norte, olhando a rua).
- `--camxf=x,y,z,ax,ay,az`: câmera fixa no ponto x,y,z olhando para ax,ay,az (para fotos).
- `--mount`: já começa montado.
- `--aim`: força a mira.
- `--shot=arquivo.png --quit=S`: salva uma captura de tela após S segundos e fecha o jogo.
- `--talk`: coloca dois moradores conversando na frente do jogador.
- `--steal=S`: S segundos depois do início, o batedor de carteiras rouba o jogador; a cada 3 s o console mostra o estado e o gesto do ladrão, o ajudante que o persegue ou escolta (e se ele está dentro ou fora da delegacia), a distância até a porta da delegacia e o dinheiro.
- `--watch-riders`: a cada 3 s mostra a fase de cada morador que vem a cavalo (longe, chegando, descendo, amarrado, indo ao cavalo, montando, partindo). Exemplo: `--time=6.99 --at=20,0,0 --watch-riders` mostra Amos Pickett chegando às 7h.
- `--bang=S[,D]`: S segundos depois do início, um tiro de bandido a D metros do jogador (12 por padrão), para ver os moradores fugirem ou correrem até o xerife. Com `--report`, o relatório conta quantos estão em `flee` e em `seek`.
- `--train=X`: põe o trem andando já na posição X (a estação fica em X = -51).
- `--watch-train`: a cada 2 s mostra a fase do trem, a velocidade, o regulador (vapor aberto), quantas baforadas já tocaram e o volume do som de cruzeiro e dos trilhos.
- `--watch-tumble`: a cada 2 s mostra a rajada e, para cada rolo de capim, a velocidade, a altura do centro acima do chão e o giro.
- `--perf`: a cada 3 s mostra o tempo de CPU por quadro (lógica e física), o número de nós e de corpos físicos ativos.
- `--in=lugar,dx,dz[,yaw[,pitch]]`: põe o jogador dentro de um prédio, em coordenadas locais (dz negativo é para dentro). Os lugares são `saloon`, `hotel`, `bank`, `barber`, `sheriff`, `general`, `guns`, `smithy`, `post`, `doctor`, `undertaker`, `boarding`, `tailor`, `newspaper`, `grocery` e `church`. Exemplo: `--in=saloon,2,-4,25,-8`.
- `--weather=clear|cloudy|rain|storm|dust`: começa com esse clima.
- `--report`: imprime o estado do jogo ao sair (NPCs, cavaleiros, conversas, trem, clima e a situação de cada morador); com `--report-riders` lista também cada cavaleiro e os cataventos.

### Cena de prévia de personagens, cavalos, armas e objetos

```bash
godot --path . res://scenes/preview.tscn -- --what=horse --speed=16 --rider=1 --cam=1.57,1.6,4.6,1.3
```

- `--what=human|horse|lineup|guns|windmill|devil|faces|wagon|acts`: uma pessoa, um cavalo, a fila com seis visuais, as armas ampliadas, o catavento, o redemoinho, os seis rostos sem chapéu (`--only=N` mostra só um), a carroça com a parelha (`--covered=0` para o leito aberto, `--turn=X` para esterçar) ou as vinte atividades dos moradores com os móveis (`--only=N` mostra só uma; `--act=N` põe a pessoa de `--what=human` fazendo a atividade N).
- Armas: `--gunact=cock|fire|reload|spent` e `--firedt=S` (o disparo acontece S segundos antes da captura).
- `--look=N`, `--style=N`: visual e jeito de esperar parado.
- `--what=expr --list=neutral,happy,sad,smile:1+jaw:0.2 --headcam --look=cam`: a mesma cabeça com expressões diferentes (emoções ou formas soltas). `--lk=N` escolhe o visual e `--set=age:0.9+beard_style:5+scar:1+braid:1` muda idade, barba (0 a 5), cicatriz (0 a 3) e trança.
- `--what=gest --list=g7@2.5,s11@0.7`: pessoas lado a lado, cada uma num gesto em laço (gN) ou num gesto único (sN), paradas no tempo indicado. Com `--horse=1` cada uma ganha um cavalo selado (por exemplo `--list=s7@0.3,s7@1.7,s7@2.9` mostra a subida no cavalo).
- `--state=idle|walk|aim|cower|sit`, `--speed=V`, `--holding=0|1|2`, `--pitch=R`, `--reload=1`, `--death=0|1`.
- Cavalo: `--speed=V` escolhe a andadura (2,2 passo, 5,5 trote, 10 meio-galope, 16,5 galope), `--rider=1`, `--saddle=0`, `--harness=1` (arreio de tração), `--coat=r,g,b` ou `--coat=nome` (por exemplo `--coat=gateado`), `--mane=r,g,b`.
- `--rider=1 --dismount=S`: o cavaleiro descendo do cavalo, S segundos depois de começar.
- `--cam=ângulo,altura,distância,alvo_y[,alvo_z]`, `--t=S --out=arquivo.png`: salva a imagem após S segundos.
- Jogo: `--autowalk` faz o jogador andar para a frente; com `--report`, o relatório mostra quantos passos (e quantos em madeira) e tiros tocaram.
- `--what=horsestrip --speed=V --n=5 --gap=3.0`: N quadros de um ciclo da andadura do cavalo lado a lado (16,5 galope, 5,5 trote), para conferir a anca, as pernas e a cauda em movimento.
- `--what=horses --coats=castanho,tordilho,pampa_preto`: vários cavalos parados lado a lado, um de cada pelagem (`--gap=2.6` muda o espaço, `--saddle=1` põe a sela). No cavalo único, `--coat=` também aceita o nome de uma pelagem.
- `--what=walkstrip --speed=V --n=8 --gap=1.0`: o ciclo de passada em N quadros lado a lado (vista de perfil), para conferir a caminhada; `--tx=X` move o alvo da câmera e `--ortho=T` usa câmera ortográfica.
- `--what=tumbleweed`: os dois formatos de rolo de capim seco lado a lado, de perto.
- `--what=rocks`: pedregulhos de granito, pedras soltas de arenito e um pedaço de mesa.
- `--what=cliffs`: uma mesa, um butte, uma agulha e uma mesa grande ao fundo, com zimbros e entulho, ao sol baixo da tarde (`--sun=` gira o sol).
- `--what=cows --list=holstein:cow:0:0,hereford:cow:0:1,angus:bull:1:1,longhorn:calf:2:0 --pose=stand|graze|moo|lie|walk|trot|alert|dead|bloat --gap=2.6`: vacas lado a lado (raça, sexo, variação, chifres).
- `--what=vultures --poses=perch,feed,mantle,sun,soar,flap,flare --gap=1.6`: urubus em cada pose.
- `--what=grass`: capim do deserto e capim verde de pasto lado a lado, com uma vaca holandesa pastando e pisando o capim.
- `--what=carrion --kind=fresh|opened|skeleton --birds=N`: um lugar de carniça com N urubus.
- `--what=walls`: amostras de cada tipo de parede (Pedra Seca, Águas Claras, adobe) e telhado; `--notex` mostra sem as fotos.
- `--what=trees`: casca e folhas fotografadas (Island Tree 02 do Poly Haven): choupo e carvalho do vale, pinheiro, choupo do rio e árvore morta.
- `--what=masonry`: alvenaria de arenito (Bricks 084 do ambientCG): calçamento, fundação, chaminé, degraus, poço e parede.

## Capturas de tela (renderizadas pelo próprio jogo)

| | |
|---|---|
| ![Título](docs/titulo.jpg) | ![Cavalgada ao pôr do sol](docs/cavalgada_por_do_sol.jpg) |
| ![Cidade à noite](docs/cidade_noite.jpg) | ![Acampamento da gangue](docs/acampamento_mira.jpg) |
| ![Saloon](docs/saloon.jpg) | ![Rua ao meio-dia](docs/rua_meio_dia.jpg) |
| ![Personagens](docs/personagens.jpg) | ![Cavalo e cavaleiro](docs/cavalo_e_cavaleiro.jpg) |
| ![Catavento na entrada da cidade](docs/catavento_entrada.jpg) | ![Trem parado na estação, com o condutor anunciando a parada](docs/trem_estacao.jpg) |
| ![Moradores a cavalo na rua principal](docs/cavaleiros.jpg) | ![Conversa entre moradores, com balão e legenda](docs/conversa.jpg) |

Cinemática de abertura (da esquerda para a direita, de cima para baixo): a grua na estrada, o travelling com o letreiro, a entrada na rua por cima do ombro, o close olhando os moradores, o contraplano do morador, o plano geral da rua e a parada na frente da cadeia:

![Cinemática de abertura](docs/cinematica.jpg)

Descendo do cavalo (seis momentos da animação):

![Desmontar](docs/desmontar.jpg)

Carroças: de toldo e de leito aberto, com a parelha no arreio de tração e o cocheiro segurando as guias:

![Carroça](docs/carroca.jpg)

O vilarejo de Poço Fundo, com o poço e a capela:

![Vilarejo](docs/vilarejo.jpg)

Águas Claras: vista do alto, a rua olhando para as montanhas, a rua olhando para o norte e o vale com capim alto e árvores:

![Águas Claras](docs/aguas_claras.jpg)

Gado (cenas de prévia): Hereford, Angus e vacas de chifre comprido lado a lado; pastando; deitadas; mugindo:

![Gado](docs/gado.jpg)

Vacas holandesas refeitas (prévia): pastando, de três quartos, lado a lado com um bezerro, e a cara de perto:

![Vacas holandesas](docs/vacas_holandesas.jpg)

Capim de fios e pasto verde: o capim seco do deserto e o verde do pasto, a vaca pastando no capim verde, e o curral com capim verde dentro do jogo:

![Capim](docs/capim.jpg)

Todas as fotos do ambientCG (rodada 22): o vilarejo de adobe com o reboco Plaster 007, o curral com o barro rachado Ground 031 e as serras com o arenito Rock 029:

![ambientCG](docs/ambientcg.jpg)

Céu fotografado (rodada 21, HDRI Morning Sky 008 B do ambientCG): o nascer do sol às 6h olhando para o leste e o pôr do sol perto das 19h olhando para o oeste:

![Céu](docs/ceu.jpg)

Veio de madeira (rodada 20, foto Wood 099 do ambientCG): as tábuas de perto na cena de prévia, com o veio flameado saltado; e no jogo, as lojas de Pedra Seca:

![Madeira](docs/madeira.jpg)

Areia do deserto (rodada 19, foto Ground 054 do ambientCG): de perto, as covinhas e marcas na areia fina pegando a luz de lado; e o deserto aberto no fim da tarde:

![Areia](docs/areia.jpg)

Árvores com casca e folhas fotografadas (rodada 24, Island Tree 02 do Poly Haven): na prévia, as árvores lado a lado e a copa de perto; e no jogo, Águas Claras:

![Árvores](docs/arvores.jpg)

Alvenaria de pedra de arenito (rodada 23, foto Bricks 084 do ambientCG): na prévia, calçamento, fundação, chaminé, degraus e poço; e no jogo, a praça com o coreto:

![Alvenaria](docs/alvenaria.jpg)

O jogador parado (rodada 17): olhando o revólver e rodando o tambor, batendo a poeira, ajeitando o cinturão, enxugando a testa e espantando moscas:

![Gestos do jogador](docs/gestos_jogador.jpg)

Serras distantes (rodada 16): o deserto aberto com os contrafortes laranja e a serra de granito ao fundo:

![Serras](docs/serras.jpg)

Cactos refeitos: saguaros canelados com braços em J, de perto as aréolas e os espinhos, e as palmas e os cactos-barril:

![Cactos](docs/cactos.jpg)

Carniça e urubus: a vaca aberta com os urubus comendo, as poses do urubu (pousado, comendo, asas abertas, ao sol, voando), o flanco aberto de perto e a ossada antiga:

![Urubus e carniça](docs/urubus.jpg)

Revólver e rifle (no alto, os dois de lado; embaixo, o revólver de perto pelos dois lados, com o cão armado, e o rifle com a alavanca abrindo depois do tiro):

![Armas](docs/armas.jpg)

Os seis rostos, de frente e de três quartos:

![Rostos](docs/rostos.jpg)

Andaduras do cavalo (linhas: passo, trote, meio-galope e galope; colunas: quatro momentos do ciclo):

![Andaduras](docs/andaduras.jpg)

Pedra Seca viva: o saloon cheio à noite (pôquer, jantar, balcão, barman e cozinheiro), a igreja na reza da manhã com o padre no altar, o barbeiro trabalhando, o xerife na mesa com o preso na cela, o armazém aberto e a rua de dia com os moradores:

![Interiores](docs/interiores.jpg)

Clima: tempestade com chuva e céu chumbo, e tempestade de areia:

![Clima](docs/clima.jpg)

A Praça da Concórdia com o coreto, e as plantações do Rancho Monteiro:

![Praça e plantações](docs/praca_plantacoes.jpg)

A passada antes e depois da correção (ciclo da caminhada em oito quadros):

![Caminhada](docs/caminhada.jpg)

O HUD com a bússola redonda (câmera virada para o oeste: o O fica no alto e o N à direita):

![HUD com bússola](docs/hud_bussola.jpg)

As pelagens dos cavalos com a nova textura de pelo:

![Pelagens](docs/pelagens.jpg)

A anca, as pernas de trás e a cauda antes e depois da correção:

![Cavalo antes e depois](docs/cavalo_antes_depois.jpg)
