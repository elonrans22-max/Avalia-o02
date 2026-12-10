#!/usr/bin/env python3
"""Gera as falas em inglês americano dos moradores (audio/voice/*.ogg).

Vozes sintetizadas offline (sem rede) e tratadas com sox para soarem menos
robóticas: equalização, compressão leve, variação de altura e andamento.
  m0  flite "rms"                       (homem, voz média)
  m1  festival "ked_diphone" (kdlpc16k)  (homem, voz grave)
  m2  flite "kal16" mais grave           (homem mais velho)
  f0  festival "cmu_us_slt_arctic_hts"   (mulher)
  f1  pico2wave en-US                    (mulher)
  f2  festival slt mais grave e lenta    (mulher mais velha)
  m3  festival "rab_diphone"            (homem com sotaque escocês)
  m4  flite "awb" mais grave             (homem, voz rouca)
  f3  pico2wave en-GB                    (mulher com sotaque inglês)
  s0  festival "ked_diphone" bem grave, rouca e oca (o esqueleto; só as
      falas skel_*), com o envelope de volume para a sincronia labial
      gravado em audio/voice/lipsync.json
Precisa de: flite, festival (+ festvox-us-slt-hts, festvox-kdlpc16k),
libttspico-utils e sox.  Uso: python3 tools/gen_voices.py [--only=prefixo]
"""
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio", "voice")

# id: (inglês, português)
LINES = {
    # cumprimentos
    "greet_0": ("Howdy.", "Olá."),
    "greet_1": ("Afternoon, stranger.", "Boa tarde, forasteiro."),
    "greet_2": ("How are you doing today?", "Como vai hoje?"),
    "greet_3": ("Hot enough for you?", "Calor suficiente pra você?"),
    "greet_4": ("Mind the dust, friend.", "Cuidado com a poeira, amigo."),
    "greet_5": ("Nice day, isn't it?", "Belo dia, não é?"),
    "greet_6": ("Can I help you with something?", "Posso ajudar em alguma coisa?"),
    "greet_7": ("You new in town?", "Você é novo na cidade?"),
    "morning_0": ("Good morning!", "Bom dia!"),
    "morning_1": ("Morning. Coffee's still hot at the boarding house.", "Bom dia. O café ainda está quente na pensão."),
    "morning_2": ("Early riser, huh? Good for you.", "Madrugou, hein? Bom pra você."),
    "evening_0": ("Good evening.", "Boa noite."),
    "evening_1": ("Getting late. Watch yourself out there.", "Está ficando tarde. Cuide-se lá fora."),
    "evening_2": ("Evening. Saloon's lively tonight.", "Boa noite. O saloon está animado hoje."),
    "reply_0": ("Good day to you too!", "Bom dia pra você também!"),
    "reply_1": ("Can't complain.", "Não posso reclamar."),
    "reply_2": ("Doing just fine, thank you.", "Tudo bem, obrigado."),
    "reply_3": ("Hot as a stove, that's for sure.", "Quente como um fogão, com certeza."),
    "reply_4": ("See you around.", "Até mais."),
    # profissões
    "bartender_0": ("What'll it be, partner?", "O que vai ser, parceiro?"),
    "bartender_1": ("Whiskey's two bits. Water's free, but nobody drinks it.", "Uísque custa duas moedas. Água é de graça, mas ninguém bebe."),
    "bartender_2": ("You break it, you pay for it.", "Quebrou, pagou."),
    "waiter_0": ("Sit anywhere you like, honey. I'll be right with you.", "Sente onde quiser, querido. Já te atendo."),
    "waiter_1": ("Today's special is beef stew and cornbread.", "O prato do dia é ensopado de carne com pão de milho."),
    "waiter_2": ("More coffee?", "Mais café?"),
    "cook_0": ("Out of my kitchen unless you're hungry!", "Fora da minha cozinha, a não ser que esteja com fome!"),
    "cook_1": ("Beans are almost ready.", "O feijão está quase pronto."),
    "piano_0": ("Got a request? I know three songs, and I play 'em all the same.", "Tem algum pedido? Sei três músicas e toco todas igual."),
    "piano_1": ("Tips go in the jar, friend.", "Gorjeta vai no pote, amigo."),
    "barber_0": ("Haircut or a shave? Take a seat.", "Corte ou barba? Sente-se."),
    "barber_1": ("Hold still now. This razor's sharp.", "Fique quieto agora. Esta navalha é afiada."),
    "barber_2": ("You look like you've been riding through a dust storm.", "Parece que você atravessou uma tempestade de poeira."),
    "hotel_0": ("Welcome to the Star Hotel. Need a room for the night?", "Bem-vindo ao Hotel Estrela. Precisa de um quarto?"),
    "hotel_1": ("Rooms are upstairs. Breakfast at seven.", "Os quartos ficam lá em cima. Café às sete."),
    "maid_0": ("Excuse me, I'm just tidying up.", "Com licença, só estou arrumando."),
    "maid_1": ("Mind your boots on my clean floor!", "Cuidado com as botas no meu chão limpo!"),
    "post_0": ("Letters, parcels, telegrams. What can I do for you?", "Cartas, pacotes, telegramas. Em que posso ajudar?"),
    "post_1": ("No mail for you today, I'm afraid.", "Receio que não haja correspondência pra você hoje."),
    "post_2": ("The telegraph line's been down since the storm.", "A linha do telégrafo caiu desde a tempestade."),
    "priest_0": ("Peace be with you, my son.", "A paz esteja com você, meu filho."),
    "priest_1": ("Service is on Sunday morning. You're always welcome.", "A missa é domingo de manhã. Você é sempre bem-vindo."),
    "priest_2": ("Even a gunslinger can find his way home.", "Até um pistoleiro pode encontrar o caminho de casa."),
    "bank_0": ("Deposits and withdrawals at the window, please.", "Depósitos e saques no guichê, por favor."),
    "bank_1": ("Our safe is the strongest in the territory.", "Nosso cofre é o mais forte do território."),
    "smith_0": ("Need a horse shod? Give me an hour.", "Precisa ferrar o cavalo? Me dê uma hora."),
    "smith_1": ("Careful, that iron's still hot.", "Cuidado, esse ferro ainda está quente."),
    "store_0": ("Take a look around. Best prices in the county.", "Dê uma olhada. Melhores preços do condado."),
    "store_1": ("Fresh flour came in on the morning train.", "Farinha fresca chegou no trem da manhã."),
    "store_2": ("Anything else I can get for you?", "Mais alguma coisa?"),
    "rosa_0": ("Supper's on the table at six. Don't be late.", "O jantar é às seis. Não se atrase."),
    "rosa_1": ("You look hungry. Sit down and eat something.", "Você parece faminto. Sente-se e coma alguma coisa."),
    "deputy_0": ("Keep your iron holstered in town, mister.", "Mantenha a arma no coldre na cidade, moço."),
    "deputy_1": ("Quiet night so far. Let's keep it that way.", "Noite tranquila até agora. Vamos manter assim."),
    "deputy_2": ("Move along.", "Circulando."),
    "prisoner_0": ("Hey! Got a key on you? I'll make it worth your while.", "Ei! Tem uma chave aí? Eu faço valer a pena."),
    "prisoner_1": ("I'm innocent, I tell you!", "Eu sou inocente, estou dizendo!"),
    "undertaker_0": ("Business is always good in a town like this.", "Os negócios sempre vão bem numa cidade como esta."),
    "undertaker_1": ("Let me guess your size... no, never mind.", "Deixa eu adivinhar seu tamanho... não, deixa pra lá."),
    "nurse_0": ("The doctor will see you shortly.", "O doutor já vai atendê-lo."),
    "nurse_1": ("Try not to get shot this week, will you?", "Tente não levar tiro esta semana, sim?"),
    # cavaleiros
    "rider_0": ("Excuse me, stranger.", "Com licença, forasteiro."),
    "rider_1": ("Make way, friend!", "Abre caminho, amigo!"),
    "rider_2": ("Road's clear to the east?", "A estrada está livre para o leste?"),
    "rider_3": ("Watch the north road. Strange folks up there.", "Cuidado na estrada norte. Tem gente estranha por lá."),
    # conversas entre moradores (falas alternadas)
    "conv_00_0": ("Seen the sky today? Not a cloud in three weeks.", "Viu o céu hoje? Nem uma nuvem há três semanas."),
    "conv_00_1": ("The ranch pond's showing its bottom. If it doesn't rain soon, I'm selling the cattle.", "O açude do rancho já mostra o fundo. Se não chover logo, vendo o gado."),
    "conv_00_2": ("Selling to who? Nobody's got money in this dust.", "Vender pra quem? Ninguém tem dinheiro nessa poeira."),
    "conv_01_0": ("The two o'clock train was late again.", "O trem das duas chegou atrasado de novo."),
    "conv_01_1": ("They say a cow was lying on the tracks by the bridge.", "Dizem que tinha uma vaca deitada no trilho perto da ponte."),
    "conv_01_2": ("A cow, or a bandit pretending to be a cow?", "Uma vaca, ou um bandido fingindo de vaca?"),
    "conv_02_0": ("Heard gunshots last night, out by the canyon.", "Ouvi tiros ontem à noite, lá pros lados do cânion."),
    "conv_02_1": ("So did I. The sheriff says it's coyote hunters.", "Eu também. O xerife diz que são caçadores de coiote."),
    "conv_02_2": ("Coyote hunters don't fire six times in a row.", "Caçador de coiote não atira seis vezes seguidas."),
    "conv_03_0": ("That windmill by the road creaks like a church door.", "Aquele catavento da estrada range que nem porta de igreja."),
    "conv_03_1": ("Needs grease. The blacksmith promised to climb up next week.", "Falta graxa. O ferreiro prometeu subir lá semana que vem."),
    "conv_03_2": ("He promised that last week, too.", "Ele prometeu isso semana passada também."),
    "conv_04_0": ("Going to the dance on Saturday?", "Vai ao baile de sábado?"),
    "conv_04_1": ("If the piano player's sober, I will.", "Se o pianista estiver sóbrio, eu vou."),
    "conv_04_2": ("Then you'd better stay home.", "Então é melhor ficar em casa."),
    "conv_05_0": ("How much is the store asking for a sack of flour?", "Quanto o armazém está pedindo no saco de farinha?"),
    "conv_05_1": ("Two dollars. Robbery with clean hands.", "Dois dólares. Um roubo de mãos limpas."),
    "conv_05_2": ("Cheaper than the robbery on the north road.", "Mais barato que o roubo na estrada norte."),
    "conv_06_0": ("Got a letter from my sister on the mail train.", "Chegou carta da minha irmã no trem do correio."),
    "conv_06_1": ("Good news?", "Boas notícias?"),
    "conv_06_2": ("She married a tonic salesman. Says his medicine cures everything.", "Casou com um vendedor de tônico. Diz que o remédio cura tudo."),
    "conv_07_0": ("This wind never stops.", "Esse vento não para nunca."),
    "conv_07_1": ("Dry wind is good for laundry and bad for the mind.", "Vento seco é bom pra roupa e ruim pro juízo."),
    "conv_07_2": ("A dust devil took my hat all the way to the cemetery fence.", "Um redemoinho levou meu chapéu até a cerca do cemitério."),
    "conv_08_0": ("There's a new stranger in town.", "Tem um forasteiro novo na cidade."),
    "conv_08_1": ("The one with the hat? Wears his gun even to the well.", "Aquele de chapéu? Anda armado até pra ir ao poço."),
    "conv_08_2": ("Everybody does. The trick is knowing when not to draw.", "Todo mundo anda. O segredo é saber quando não sacar."),
    "conv_09_0": ("Cattle prices dropped again at the station.", "O preço do gado caiu de novo na estação."),
    "conv_09_1": ("Blame the railroad. They bring cheaper beef from the south.", "Culpa da ferrovia. Trazem carne mais barata do sul."),
    "conv_09_2": ("We used to drive the herd on horseback. Honest work.", "A gente tocava a boiada a cavalo. Trabalho honesto."),
    "conv_10_0": ("My horse threw a shoe on the hill.", "Meu cavalo perdeu uma ferradura na subida."),
    "conv_10_1": ("Take him to the smithy before he goes lame.", "Leve ao ferreiro antes que ele manque."),
    "conv_10_2": ("I will, but he charges like the shoes are silver.", "Levo, mas ele cobra como se a ferradura fosse de prata."),
    "conv_11_0": ("They say somebody found gold in the dry creek.", "Dizem que alguém achou ouro no riacho seco."),
    "conv_11_1": ("Every year somebody finds gold in the dry creek.", "Todo ano alguém acha ouro no riacho seco."),
    "conv_11_2": ("And every year they come back with sand in their boots.", "E todo ano voltam só com areia nas botas."),
    "conv_12_0": ("The church roof's leaking again.", "O telhado da igreja está pingando de novo."),
    "conv_12_1": ("I'll bring some boards from the old barn.", "Eu levo umas tábuas do celeiro velho."),
    "conv_12_2": ("I'll bring the nails. And a prayer, in case it rains.", "Eu levo os pregos. E uma reza, caso chova."),
    "conv_13_0": ("Morning! Had your coffee yet?", "Bom dia! Já tomou café?"),
    "conv_13_1": ("Saloon coffee? That's just mud with sugar.", "Café do saloon? Aquilo é lama com açúcar."),
    "conv_13_2": ("At least it's hot mud.", "Pelo menos é lama quente."),
    "conv_14_0": ("Did you hear Walter shaved the mayor's mustache off by mistake?", "Soube que o Walter raspou o bigode do prefeito sem querer?"),
    "conv_14_1": ("By mistake? Walter never makes mistakes with that razor.", "Sem querer? O Walter nunca erra com aquela navalha."),
    "conv_14_2": ("That's what worries me.", "É isso que me preocupa."),
    "conv_15_0": ("Dona Rosa's pie is the best thing in this whole territory.", "A torta da Dona Rosa é a melhor coisa deste território."),
    "conv_15_1": ("Don't let the saloon cook hear you say that.", "Não deixe o cozinheiro do saloon ouvir isso."),
    "conv_15_2": ("He knows. That's why he's always so grumpy.", "Ele sabe. Por isso vive emburrado."),
    # saloon: falas avulsas das mesas
    "table_0": ("Raise you five.", "Aumento cinco."),
    "table_1": ("I fold. These cards hate me.", "Desisto. Essas cartas me odeiam."),
    "table_2": ("Another round over here!", "Mais uma rodada aqui!"),
    "table_3": ("Full house! Read 'em and weep, boys.", "Full house! Chorem, rapazes."),
    "table_4": ("This stew's better than yesterday.", "Esse ensopado está melhor que ontem."),
    "table_5": ("To your health!", "À sua saúde!"),
    # ---- conversas novas: histórias, reclamações, discussões e piadas
    # (o terceiro campo é a emoção de quem fala: o rosto e o corpo mudam)
    "conv_16_0": ("You remember old Hank, the mule skinner?", "Lembra do velho Hank, o tropeiro?", "neutral"),
    "conv_16_1": ("The one who wrestled a bear for a bottle of rye?", "Aquele que lutou com um urso por uma garrafa de uísque?", "happy"),
    "conv_16_2": ("Turned out the bear was his brother-in-law in a fur coat.", "No fim o urso era o cunhado dele de casaco de pele.", "happy"),
    "conv_16_3": ("And Hank still lost!", "E o Hank ainda perdeu!", "laugh"),
    "conv_17_0": ("That banker charged me interest on interest.", "Aquele banqueiro me cobrou juros sobre juros.", "angry"),
    "conv_17_1": ("That's how they get rich and we stay dusty.", "É assim que eles enriquecem e a gente continua na poeira.", "angry"),
    "conv_17_2": ("One day I'll put my money under the mattress like grandpa.", "Um dia eu guardo o dinheiro debaixo do colchão, como o vovô.", "sad"),
    "conv_18_0": ("You let your hogs into my corn again!", "Você deixou seus porcos entrarem no meu milho de novo!", "angry"),
    "conv_18_1": ("Your fence has more holes than a sieve!", "A sua cerca tem mais buraco que peneira!", "angry"),
    "conv_18_2": ("Then mend it with your hog money!", "Então conserta com o dinheiro dos seus porcos!", "angry"),
    "conv_18_3": ("Fine. Bring the hammer, I'll bring the nails.", "Tá bom. Traz o martelo, eu levo os pregos.", "worry"),
    "conv_19_0": ("We buried the Miller boy this morning.", "Enterramos o menino dos Miller hoje de manhã.", "sad"),
    "conv_19_1": ("Fever took him, poor soul. Only nine years old.", "Foi a febre, coitado. Só nove anos.", "sad"),
    "conv_19_2": ("I'll bring his mother a pie tonight.", "Vou levar uma torta pra mãe dele hoje à noite.", "sad"),
    "conv_20_0": ("Did you hear? The stage was robbed near the canyon.", "Soube? A diligência foi assaltada perto do cânion.", "worry"),
    "conv_20_1": ("Again? Third time since spring.", "De novo? Terceira vez desde a primavera.", "surprise"),
    "conv_20_2": ("The sheriff can't be everywhere at once.", "O xerife não pode estar em todo lugar.", "worry"),
    "conv_20_3": ("Then the sheriff ought to hire more deputies.", "Então o xerife devia contratar mais ajudantes.", "angry"),
    "conv_21_0": ("My wife made biscuits so hard I shod my horse with them.", "Minha mulher fez um biscoito tão duro que ferrei o cavalo com ele.", "happy"),
    "conv_21_1": ("Better tell her that before she hears it from me.", "Melhor contar pra ela antes que ela saiba por mim.", "laugh"),
    "conv_21_2": ("You do and I'll feed you the whole batch.", "Se contar, te faço comer a fornada inteira.", "laugh"),
    "conv_22_0": ("Back in Tennessee my pa raised tobacco.", "Lá no Tennessee meu pai plantava fumo.", "neutral"),
    "conv_22_1": ("Why'd you come west?", "Por que veio pro oeste?", "neutral"),
    "conv_22_2": ("The war took the farm. Took my brothers too.", "A guerra levou a fazenda. Levou meus irmãos também.", "sad"),
    "conv_22_3": ("Out here, at least the dust don't ask which side you were on.", "Aqui, pelo menos, a poeira não pergunta de que lado você lutou.", "sad"),
    "conv_23_0": ("That coffee at the boarding house could raise the dead.", "O café da pensão ressuscita defunto.", "happy"),
    "conv_23_1": ("Don't let the undertaker hear you. He'll lose business.", "Não deixa o agente funerário ouvir. Ele perde freguesia.", "laugh"),
    "conv_23_2": ("Ha! He'd bury the pot just to be sure.", "Ha! Ele enterrava o bule só por garantia.", "laugh"),
    "conv_24_0": ("I don't trust that new fellow at the hotel.", "Não confio naquele sujeito novo do hotel.", "suspicious"),
    "conv_24_1": ("The one with the fancy boots? Says he sells Bibles.", "O de bota chique? Diz que vende Bíblia.", "suspicious"),
    "conv_24_2": ("A Bible salesman with a gun on each hip.", "Vendedor de Bíblia com um revólver em cada lado.", "suspicious"),
    "conv_24_3": ("Maybe he sells the Old Testament. Eye for an eye.", "Vai ver vende o Velho Testamento. Olho por olho.", "happy"),
    "conv_25_0": ("My back is killing me. I've been splitting rails all week.", "Minhas costas estão me matando. Rachei mourão a semana toda.", "tired"),
    "conv_25_1": ("Go see Doc. He's got a liniment that smells like a mule.", "Vai no doutor. Ele tem um unguento com cheiro de mula.", "neutral"),
    "conv_25_2": ("Does it work?", "Funciona?", "neutral"),
    "conv_25_3": ("No, but you'll forget about your back.", "Não, mas você esquece das costas.", "laugh"),
    "conv_26_0": ("You owe me two dollars from the card game.", "Você me deve dois dólares do carteado.", "angry"),
    "conv_26_1": ("I owe you nothing. You had an ace in your sleeve.", "Não te devo nada. Você tinha um ás na manga.", "angry"),
    "conv_26_2": ("That's a lie and you know it!", "Isso é mentira e você sabe!", "angry"),
    "conv_26_3": ("Then roll up your sleeve and prove it.", "Então arregaça a manga e prova.", "suspicious"),
    "conv_27_0": ("The church needs a new bell rope.", "A igreja precisa de uma corda nova pro sino.", "neutral"),
    "conv_27_1": ("The old one snapped during the wedding last Sunday.", "A velha arrebentou no casamento de domingo.", "surprise"),
    "conv_27_2": ("The groom took it as a sign and ran off.", "O noivo achou que era sinal e fugiu.", "laugh"),
    "conv_28_0": ("Have you seen my boy? He went to the creek at noon.", "Viu meu menino? Ele foi pro riacho ao meio-dia.", "worry"),
    "conv_28_1": ("I saw him by the livery, feeding the horses.", "Vi ele no estábulo, dando comida pros cavalos.", "neutral"),
    "conv_28_2": ("Thank the Lord. I'll tan his hide when I find him.", "Graças a Deus. Vou dar uma coça nele quando achar.", "angry"),
    "conv_29_0": ("When I was young I rode with the Pony Express.", "Quando era moço eu cavalgava no correio a cavalo.", "happy"),
    "conv_29_1": ("Must've been a hard life.", "Devia ser uma vida dura.", "neutral"),
    "conv_29_2": ("Two hundred miles a day, Indians, rivers, blizzards.", "Trezentos quilômetros por dia, rios, nevascas.", "neutral"),
    "conv_29_3": ("And now I can't climb the hotel stairs without a rest.", "E agora não subo a escada do hotel sem descansar.", "sad"),
    "conv_30_0": ("They're raising the price of whiskey again.", "Vão aumentar o preço do uísque de novo.", "angry"),
    "conv_30_1": ("That's it. I'm taking the pledge.", "Pronto. Vou largar a bebida.", "worry"),
    "conv_30_2": ("You took the pledge last month.", "Você largou mês passado.", "suspicious"),
    "conv_30_3": ("And it was the worst week of my life.", "E foi a pior semana da minha vida.", "laugh"),
    "conv_31_0": ("The doctor's daughter is getting married.", "A filha do doutor vai casar.", "happy"),
    "conv_31_1": ("To that telegraph boy? He blushes when he says hello.", "Com aquele rapaz do telégrafo? Ele fica vermelho pra dar bom dia.", "surprise"),
    "conv_31_2": ("Well, he must've said more than hello.", "Bom, ele deve ter dito mais que bom dia.", "laugh"),
    # ---- comentários sobre o que acontece na cidade
    "ev_shots_0": ("Gunshots! Get off the street!", "Tiros! Saiam da rua!", "fear"),
    "ev_shots_1": ("Lord almighty, somebody's shooting!", "Deus do céu, alguém está atirando!", "fear"),
    "ev_shots_2": ("Somebody fetch the sheriff!", "Alguém chame o xerife!", "fear"),
    "ev_after_0": ("Did you hear that shooting earlier?", "Ouviu aquele tiroteio mais cedo?", "worry"),
    "ev_after_1": ("This town ain't safe no more.", "Essa cidade não é mais segura.", "worry"),
    "ev_after_2": ("I nearly dropped my groceries when the shooting started.", "Quase derrubei as compras quando começou o tiroteio.", "worry"),
    "ev_body_0": ("Lord have mercy, that man's dead!", "Deus tenha piedade, esse homem está morto!", "fear"),
    "ev_body_1": ("Somebody cover him up. There's children around.", "Alguém cubra ele. Tem criança por perto.", "sad"),
    "ev_train_0": ("There goes the train. Right on time for once.", "Lá vai o trem. Na hora, pra variar.", "happy"),
    "ev_train_1": ("I'm waiting on a package from Saint Louis.", "Estou esperando uma encomenda de Saint Louis.", "neutral"),
    "ev_rain_0": ("Rain! Finally, praise be!", "Chuva! Finalmente, graças a Deus!", "happy"),
    "ev_rain_1": ("Get inside before you're soaked to the bone.", "Entra antes de ficar encharcado até os ossos.", "worry"),
    "ev_storm_0": ("That thunder's close. Get the horses in!", "Esse trovão está perto. Recolhe os cavalos!", "fear"),
    "ev_dust_0": ("Dust storm coming! Cover your face!", "Tempestade de areia! Cubra o rosto!", "fear"),
    "ev_late_0": ("Getting late. I ought to be in bed.", "Está ficando tarde. Eu já devia estar na cama.", "tired"),
    "ev_heat_0": ("Hot enough to fry an egg on a saddle.", "Calor de fritar ovo na sela.", "tired"),
    "ev_morning_0": ("Another day, another dollar. If I'm lucky.", "Mais um dia, mais um dólar. Se eu tiver sorte.", "tired"),
    # ---- reações ao jogador
    "react_aim_0": ("Easy, mister! I ain't armed!", "Calma, moço! Eu não estou armado!", "fear"),
    "react_aim_1": ("Please, don't shoot! I got a family!", "Por favor, não atire! Eu tenho família!", "fear"),
    "react_aim_2": ("Take whatever you want, just put that gun down!", "Leva o que quiser, só abaixa essa arma!", "fear"),
    "react_gun_0": ("Put that iron away, friend. This is a peaceful town.", "Guarda esse ferro, amigo. Essa cidade é pacata.", "worry"),
    "react_gun_1": ("Careful where you point that thing.", "Cuidado pra onde aponta essa coisa.", "worry"),
    "react_bump_0": ("Hey! Watch where you're going!", "Ei! Olha por onde anda!", "angry"),
    "react_bump_1": ("Mind your elbows, stranger.", "Cuidado com os cotovelos, forasteiro.", "angry"),
    "react_bump_2": ("Well, excuse you!", "Ora, com licença, hein!", "angry"),
    "react_stare_0": ("Something on my face, mister?", "Tem alguma coisa na minha cara, moço?", "suspicious"),
    "react_stare_1": ("You lost, stranger?", "Está perdido, forasteiro?", "suspicious"),
    "react_hero_0": ("Thank you for what you did for this town, mister.", "Obrigado pelo que fez por essa cidade, moço.", "happy"),
    "react_hero_1": ("There goes a good man. They don't make many like him.", "Lá vai um homem bom. Não fazem muitos assim.", "happy"),
    "react_villain_0": ("Stay away from my family.", "Fique longe da minha família.", "fear"),
    "react_villain_1": ("That's the one they talk about. Don't look at him.", "É aquele de quem falam. Não olha pra ele.", "fear"),
    "react_wanted_0": ("That's the face from the poster! Sheriff!", "É a cara do cartaz! Xerife!", "fear"),
    "react_shot_near_0": ("You nearly took my head off, you fool!", "Quase arrancou minha cabeça, seu doido!", "angry"),
    "react_hello_0": ("Afternoon, mister.", "Boa tarde, moço.", "neutral"),
    "react_hello_1": ("Nice day, ain't it?", "Bonito dia, não é?", "happy"),
    "react_hello_2": ("Evening.", "Boa noite.", "neutral"),
    "react_hello_3": ("Welcome to Pedra Seca, stranger.", "Bem-vindo a Pedra Seca, forasteiro.", "happy"),
    # ---- pedir ajuda e resposta da lei
    "help_0": ("Sheriff! There's trouble in the street!", "Xerife! Tem confusão na rua!", "fear"),
    "help_1": ("Deputy! Somebody's shooting near the saloon!", "Ajudante! Tem gente atirando perto do saloon!", "fear"),
    "law_reply_0": ("Stay here. I'll handle it.", "Fique aqui. Eu cuido disso.", "angry"),
    "law_reply_1": ("Get inside and bar the door.", "Entre e tranque a porta.", "worry"),
    # ---- informações sobre a cidade (quando o jogador pergunta)
    "info_0": ("The bank's on the main street. Don't get any ideas.", "O banco fica na rua principal. Nem pense besteira.", "suspicious"),
    "info_1": ("Best coffee is at Rosa's boarding house. Best whiskey too, if you ask quietly.", "O melhor café é na pensão da Rosa. O melhor uísque também, se pedir baixinho.", "happy"),
    "info_2": ("If you need a doctor, Doc Amaral is across from the store.", "Se precisar de médico, o doutor Amaral fica em frente ao armazém.", "neutral"),
    "info_3": ("The train stops twice a day at the station, east end of town.", "O trem para duas vezes por dia na estação, na ponta leste.", "neutral"),
    "info_4": ("Poço Fundo is the adobe village down the west road. Good people.", "Poço Fundo é o vilarejo de adobe na estrada oeste. Gente boa.", "happy"),
    "info_5": ("Águas Claras is down the green valley, by the river. Prettier than here.", "Águas Claras fica no vale verde, perto do rio. Mais bonita que aqui.", "neutral"),
    "info_6": ("Stay clear of the canyon at night. The Varga gang rides there.", "Fique longe do cânion à noite. A gangue Varga anda por lá.", "worry"),
    "info_7": ("The livery will keep your horse fed for a few coins.", "O estábulo cuida do seu cavalo por umas moedas.", "neutral"),
    "info_8": ("Church bell rings at six, noon and six. Mass at nine on Sundays.", "O sino toca às seis, ao meio-dia e às seis. Missa às nove no domingo.", "neutral"),
    # ---- profissões novas
    "stable_0": ("Mornin'. I'll brush him down and give him oats.", "Bom dia. Vou escovar ele e dar aveia.", "happy"),
    "stable_1": ("That's a fine animal. Treat him right and he'll carry you to Mexico.", "Bonito animal. Trate bem que ele te leva até o México.", "happy"),
    "stable_2": ("Mind the gray mare. She bites.", "Cuidado com a égua tordilha. Ela morde.", "worry"),
    "thief_0": ("Oh, pardon me, mister. Clumsy me.", "Ah, desculpe, moço. Que desastrado.", "happy"),
    "thief_1": ("Alright, alright! Here's your money back!", "Tá bom, tá bom! Toma seu dinheiro de volta!", "fear"),
    "thief_2": ("You'll never catch me, old timer!", "Você nunca vai me pegar, velhote!", "laugh"),
    "chase_0": ("Stop, thief!", "Pare, ladrão!", "angry"),
    "chase_1": ("Hold it right there!", "Parado aí!", "angry"),
    "chase_2": ("You there! Stop in the name of the law!", "Você aí! Pare em nome da lei!", "angry"),
    "caught_0": ("Gotcha. You're coming with me.", "Te peguei. Você vem comigo.", "angry"),
    "jail_0": ("In you go. The judge will see you in the morning.", "Pra dentro. O juiz te vê de manhã.", "angry"),
    "jail_1": ("Sit tight. You've got all night to think it over.", "Fica quieto aí. Tem a noite toda pra pensar.", "neutral"),
    "caught_1": ("Here's your money, mister. He won't bother you again.", "Seu dinheiro, moço. Ele não vai mais te incomodar.", "neutral"),
    "ride_0": ("Easy, girl. We're here.", "Calma, menina. Chegamos.", "happy"),
    "ride_1": ("Come on, let's go home.", "Vamos, vamos pra casa.", "neutral"),
    "ride_2": ("Whoa there. Easy now.", "Ôa. Devagar agora.", "neutral"),
    "traveler_0": ("Long ride from Kansas City. Is there a decent hotel?", "Longa viagem de Kansas City. Tem hotel decente aqui?", "tired"),
    "traveler_1": ("I'm heading to California. Gold or nothing!", "Estou indo pra Califórnia. Ouro ou nada!", "happy"),
    "traveler_2": ("Nice little town. Quiet. Too quiet, maybe.", "Cidadezinha bonita. Calma. Calma demais, talvez.", "suspicious"),
    "cowboy_0": ("Herd's thirsty. Creek's dry. Same old story.", "A boiada está com sede. O riacho secou. A mesma história.", "tired"),
    "cowboy_1": ("Spent three days chasing a stray calf. Found it asleep by the windmill.", "Passei três dias atrás de um bezerro perdido. Achei dormindo no catavento.", "laugh"),
    "farmer_0": ("If it don't rain soon, the corn won't make it.", "Se não chover logo, o milho não vinga.", "worry"),
    "farmer_1": ("Crows ate half my seed. The scarecrow's useless.", "Os corvos comeram metade da semente. O espantalho não serve pra nada.", "angry"),
    "gambler_0": ("Care for a hand of poker, friend? Friendly stakes.", "Quer uma mão de pôquer, amigo? Apostas amigáveis.", "happy"),
    "gambler_1": ("Lady Luck's been cold to me all week.", "A sorte anda fria comigo a semana toda.", "sad"),
    # ---- tosse, bocejo e outras pequenas falas sem palavras
    "yawn_0": ("Aaah... hmm.", "(boceja)", "tired"),
    # Zé Ossada, o esqueleto (só na voz s0)
    "skel_greet_0": ("Howdy, partner! Don't mind me, I'm all skin and bones. Mostly bones.", "Olá, parceiro! Não repare, sou só pele e osso. Mais osso."),
    "skel_greet_1": ("Well, look who's still breathing! Lucky you.", "Ora, vejam quem ainda respira! Sorte sua."),
    "skel_greet_2": ("Evening! Fine night for a stroll, ain't it?", "Boa noite! Bela noite para um passeio, não é?"),
    "skel_greet_3": ("Folks call me Bones. Pleased to meet ya.", "O pessoal me chama de Ossada. Prazer em conhecer."),
    "skel_joke_0": ("Why don't skeletons fight each other? They ain't got the guts!", "Por que esqueletos não brigam? Não têm estômago pra isso!"),
    "skel_joke_1": ("I'd tip my hat, but my head might come off with it.", "Eu tiraria o chapéu, mas a cabeça podia vir junto."),
    "skel_joke_2": ("Doc says I need more calcium. Ha!", "O doutor diz que preciso de mais cálcio. Ha!"),
    "skel_boo": ("Boo!", "Buu!"),
    "skel_prank_0": ("Ha! Gotcha good!", "Ha! Te peguei direitinho!"),
    "skel_laugh_0": ("Hah hah hah hah hah!", "Ha ha ha ha ha!"),
    "skel_scared_0": ("Whoa! Easy with that iron! I rattle when I'm nervous!", "Opa! Calma com esse ferro! Eu chacoalho quando fico nervoso!"),
    "skel_scared_1": ("Lord almighty, not again!", "Meu Deus do céu, de novo não!"),
    "skel_angry_0": ("Point that thing somewhere else, mister!", "Aponte isso pra outro lado, moço!"),
    "skel_angry_1": ("You lookin' for trouble? I got a bone to pick with you!", "Tá procurando encrenca? Tenho um osso pra roer com você!"),
    "skel_susp_0": ("Hmm. I got my eye sockets on you, stranger.", "Hum. Estou de olho em você, forasteiro. Bom, de órbita."),
    "skel_drunk_0": ("One more whiskey. It goes right through me anyway.", "Mais um uísque. Passa direto por mim mesmo."),
    "skel_drunk_1": ("Who moved the floor?", "Quem mexeu no chão?"),
    "skel_revive_0": ("Can't kill what's already dead, friend!", "Não dá pra matar quem já morreu, amigo!"),
    "skel_wake_0": ("Mornin'. Ugh, my back. All two hundred and six of 'em.", "Bom dia. Ai, minhas costas. Todos os duzentos e seis ossos."),
    "skel_dance_0": ("Yeehaw! Now that's music for old bones!", "Iuhuu! Isso sim é música pra ossos velhos!"),
    "skel_pray_0": ("Don't worry, Father. I already know how it ends.", "Não se preocupe, padre. Eu já sei como termina."),
    "skel_barber_0": ("Just a little off the top. There ain't much left.", "Só aparar em cima. Não sobrou muita coisa."),
}

VOICES = ["m0", "m1", "m2", "m3", "m4", "f0", "f1", "f2", "f3"]


def run(cmd, **kw):
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, **kw)


def synth(text, voice, wav):
    if voice == "m0":
        run(["flite", "-voice", "rms", "-t", text, "-o", wav])
    elif voice == "m2":
        run(["flite", "-voice", "kal16", "-t", text, "-o", wav])
    elif voice == "m1":
        run(["text2wave", "-eval", "(voice_ked_diphone)", "-o", wav], input=text.encode())
    elif voice in ("f0", "f2"):
        run(["text2wave", "-eval", "(voice_cmu_us_slt_arctic_hts)", "-o", wav], input=text.encode())
    elif voice == "f1":
        run(["pico2wave", "-l", "en-US", "-w", wav, text])
    elif voice == "m3":
        run(["text2wave", "-eval", "(voice_rab_diphone)", "-o", wav], input=text.encode())
    elif voice == "m4":
        run(["flite", "-voice", "awb", "-t", text, "-o", wav])
    elif voice == "f3":
        run(["pico2wave", "-l", "en-GB", "-w", wav, text])
    elif voice == "s0":
        run(["text2wave", "-eval", "(voice_ked_diphone)", "-o", wav], input=text.encode())


# tratamento de cada voz: altura (centésimos), andamento e timbre
POST = {
    "m0": ["pitch", "-60", "tempo", "0.94", "bass", "+4", "treble", "-2"],
    "m1": ["pitch", "-120", "tempo", "0.96", "bass", "+5"],
    "m2": ["pitch", "-230", "tempo", "0.9", "bass", "+5", "treble", "-3"],
    "f0": ["tempo", "0.97", "bass", "+2"],
    "f1": ["pitch", "+40", "tempo", "0.95", "treble", "-2"],
    "f2": ["pitch", "-180", "tempo", "0.92", "bass", "+3"],
    "m3": ["pitch", "-90", "tempo", "0.95", "bass", "+4"],
    "m4": ["pitch", "-160", "tempo", "0.93", "bass", "+5", "overdrive", "2", "treble", "-2"],
    "f3": ["pitch", "-40", "tempo", "0.96", "bass", "+2", "treble", "-2"],
    # esqueleto: grave, arrastado, rouco e "oco" (eco curto de caixa vazia)
    "s0": ["gain", "-5", "pitch", "-300", "tempo", "0.9", "bass", "+6", "overdrive", "4", "echo", "0.8", "0.6", "14", "0.3", "reverb", "18", "channels", "1"],
}


def voices_for(lid):
    return ["s0"] if lid.startswith("skel_") else VOICES


def lipsync(paths):
    """Sincronia labial de cada fala, 30 quadros por segundo:
    "e" = volume (abertura da boca), "t" = timbre (centróide do espectro:
    agudo = boca larga, como em "ee"; grave = bico, como em "oo"). Letras de
    'a' (0) a 'z' (1)."""
    import numpy as np
    out = {}
    for key, path in paths:
        raw = subprocess.run(["sox", path, "-t", "raw", "-e", "signed", "-b", "16", "-c", "1", "-r", "8000", "-"],
                             check=True, capture_output=True).stdout
        x = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
        hop = 8000 // 30
        n = max(1, len(x) // hop)
        rms = np.zeros(n)
        cen = np.zeros(n)
        win = np.hanning(hop)
        freqs = np.fft.rfftfreq(hop, 1.0 / 8000.0)
        for i in range(n):
            seg = x[i * hop:(i + 1) * hop]
            if len(seg) < hop:
                seg = np.pad(seg, (0, hop - len(seg)))
            rms[i] = np.sqrt(np.mean(seg ** 2) + 1e-9)
            sp = np.abs(np.fft.rfft(seg * win))
            band = (freqs > 200) & (freqs < 3500)
            cen[i] = np.sum(freqs[band] * sp[band]) / (np.sum(sp[band]) + 1e-9)
        ref = np.percentile(rms, 95) + 1e-6
        v = np.clip((rms / ref - 0.12) / 0.88, 0.0, 1.0) ** 0.8
        v = np.convolve(v, [0.25, 0.5, 0.25], mode="same")
        voiced = v > 0.15
        if voiced.any():
            lo, hi = np.percentile(cen[voiced], 10), np.percentile(cen[voiced], 90)
        else:
            lo, hi = 800.0, 2000.0
        t = np.clip((cen - lo) / max(hi - lo, 1.0), 0.0, 1.0)
        t = np.where(voiced, t, 0.5)
        t = np.convolve(t, [0.25, 0.5, 0.25], mode="same")
        enc = lambda a: "".join(chr(97 + int(round(min(25, max(0, q * 25))))) for q in a)
        out[key] = {"e": enc(v), "t": enc(t)}
    return out


def process(src, voice, dst):
    fx = ["highpass", "80", "lowpass", "7200"] + POST[voice] + [
        "compand", "0.02,0.2", "-60,-60,-30,-18,-10,-8,0,-6", "0", "-90", "0.05",
        "equalizer", "2800", "1.2q", "+3",
        "pad", "0.05", "0.1", "norm", "-2", "rate", "22050"]
    run(["sox", src, "-C", "3", dst] + fx)


def main():
    only = ""
    for a in sys.argv[1:]:
        if a.startswith("--only="):
            only = a[7:]
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "lines.json"), "w", encoding="utf-8") as f:
        json.dump({k: ({"en": v[0], "pt": v[1], "emo": v[2]} if len(v) > 2 else {"en": v[0], "pt": v[1]}) for k, v in LINES.items()}, f, ensure_ascii=False, indent=1)
    with tempfile.TemporaryDirectory() as tmp:
        n = 0
        for lid, ln in LINES.items():
            en = ln[0]
            if only and not lid.startswith(only):
                continue
            for v in voices_for(lid):
                dst = os.path.join(OUT, f"{lid}_{v}.ogg")
                if os.path.exists(dst) and not only:
                    continue
                raw = os.path.join(tmp, "raw.wav")
                synth(en, v, raw)
                process(raw, v, dst)
                n += 1
        print("falas geradas:", n)
    paths = [(f"{lid}_{v}", os.path.join(OUT, f"{lid}_{v}.ogg")) for lid in LINES for v in voices_for(lid)]
    paths = [(k, p) for k, p in paths if os.path.exists(p)]
    with open(os.path.join(OUT, "lipsync.json"), "w", encoding="utf-8") as f:
        json.dump(lipsync(paths), f, indent=0)


if __name__ == "__main__":
    main()
