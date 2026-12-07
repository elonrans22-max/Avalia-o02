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
}

VOICES = ["m0", "m1", "m2", "f0", "f1", "f2"]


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


# tratamento de cada voz: altura (centésimos), andamento e timbre
POST = {
    "m0": ["pitch", "-60", "tempo", "0.94", "bass", "+4", "treble", "-2"],
    "m1": ["pitch", "-120", "tempo", "0.96", "bass", "+5"],
    "m2": ["pitch", "-230", "tempo", "0.9", "bass", "+5", "treble", "-3"],
    "f0": ["tempo", "0.97", "bass", "+2"],
    "f1": ["pitch", "+40", "tempo", "0.95", "treble", "-2"],
    "f2": ["pitch", "-180", "tempo", "0.92", "bass", "+3"],
}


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
        json.dump({k: {"en": v[0], "pt": v[1]} for k, v in LINES.items()}, f, ensure_ascii=False, indent=1)
    with tempfile.TemporaryDirectory() as tmp:
        n = 0
        for lid, (en, _pt) in LINES.items():
            if only and not lid.startswith(only):
                continue
            for v in VOICES:
                dst = os.path.join(OUT, f"{lid}_{v}.ogg")
                if os.path.exists(dst) and not only:
                    continue
                raw = os.path.join(tmp, "raw.wav")
                synth(en, v, raw)
                process(raw, v, dst)
                n += 1
        print("falas geradas:", n)


if __name__ == "__main__":
    main()
