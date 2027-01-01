# MyFriendPet para KOReader
Read in English: [README.md](README.md)

O MyFriendPet é um monstrinho em pixel art que vive no seu leitor. Ele sente fome, sono e se suja com o tempo, e
você cuida dele: dá comida, brinca, limpa e coloca para dormir. Ele nunca morre. Ele cresce com as páginas que você
lê ou, se preferir, com tempo e carinho. Os desenhos usam 4 tons de cinza, feitos para e-ink.

<p align="center">
  <img src="docs/images/pet-screen.jpg" width="360" alt="A tela do MyFriendPet em um Kindle: um gato em pixel art dormindo, as barras de Barriga, Alegria, Energia e Higiene, os dias até a próxima forma e os botões Alimentar, Brincar, Limpar, Acordar e Álbum">
  <br>
  <em>A tela do pet: o monstrinho, as quatro necessidades e os botões de cuidado. A captura usa a interface em inglês.</em>
</p>

O plugin foi testado somente no **Kindle de 10ª geração (2019, tela de 6")**. Ele pode funcionar em outros aparelhos, mas isso não foi verificado.

## Instalar
Copie a pasta `myfriendpet.koplugin` para `koreader/plugins/` e reinicie o KOReader.
- Kobo: `.adds/koreader/plugins/`
- Kindle e PocketBook: `koreader/plugins` ou `applications/koreader/plugins`, conforme o aparelho
- Android: `/sdcard/koreader/plugins/`

## Jogar
Abra em **menu superior → Ferramentas → MyFriendPet** (pode estar na segunda página ou em "Mais ferramentas").
Também dá para associar a um gesto (ação "MyFriendPet").

O monstrinho aparece com a bateria do aparelho no canto superior esquerdo (na tela de descanso, o valor é o da
última atualização). Dali você dá comida, brinca, limpa e coloca para dormir, e abre o álbum de famílias.

O jogo tem dois modos, e as regras deles nunca se misturam:
- **Modo leitura** (padrão): o monstrinho cresce com as páginas que você lê.
- **Modo Cuidado**: o monstrinho cresce com tempo e carinho. Ative em **MyFriendPet → Modo Cuidado (tempo e
  carinho)**.

### Escolha seu primeiro monstrinho
Quando ainda não há monstrinho (na primeira vez que você abre o plugin), o jogo não dá um para você. Ele mostra a
tela "Escolha seu primeiro monstrinho", uma lista com todos os iniciais disponíveis. Toque em um nome para começar
com ele. Se fechar a lista sem escolher, nada é criado e a lista aparece de novo na próxima vez que abrir o plugin.

### Novo jogo
**MyFriendPet → Novo jogo** recomeça do zero. Depois de uma confirmação, apaga o álbum, o monstrinho atual, os
petiscos e as páginas, e deixa você escolher um novo inicial na mesma lista. O Modo Cuidado e as configurações de
atualização mantêm seus valores. O item fica desativado enquanto não há monstrinho.

## Mostrar o monstrinho na tela de descanso
Selecione **MyFriendPet** em **Tela → Tela de descanso → Papel de parede** (em inglês: Screen → Sleep screen →
Wallpaper). Ao dormir, o aparelho mostra o monstrinho como ele está naquele momento (imagem parada, sem botões).
Selecione outro papel de parede para voltar a ele.
Funciona onde o KOReader controla a tela de descanso, como Kobo e Kindle sem anúncios.
Também funciona com o plugin [RandomImage](https://github.com/MarceloMachadoxD/randomimage.koplugin) instalado: o MyFriendPet é mais uma escolha na mesma lista.

### Atualizar com a tela bloqueada
Com o MyFriendPet como papel de parede, **MyFriendPet → Atualizar com a tela bloqueada** fica disponível. O
aparelho acorda por um alarme, redesenha o monstrinho e volta a dormir. Cada atualização conta o tempo que passou,
então um monstrinho com fome ou sujo aparece triste na tela de bloqueio. Opções:
- Desligado (padrão)
- 1 hora
- 3 horas
- 6 horas
- 12 horas (recomendado, economiza bateria)
- 24 horas (recomendado, economiza bateria)
- Personalizado (minutos)...

O intervalo personalizado deve ser um número inteiro de **5 minutos ou mais**. O Kindle fica pronto para suspender
cerca de um minuto depois de bloquear, e o KOReader descarta um alarme que já esteja no passado nesse momento.
Intervalos abaixo de 60 minutos mostram um aviso, porque atualizações frequentes gastam a bateria. Um valor salvo que
não seja válido conta como Desligado.

**Parar abaixo do nível de bateria** define a porcentagem de bateria abaixo da qual a atualização para (0 a 100,
padrão 20%).

Com o aparelho carregando, o alarme do relógio do aparelho não dispara. Nesse caso o plugin usa um temporizador
de software, impede o Kindle de suspender sozinho até ele disparar e ignora o limite de bateria. Ao desligar o
carregador, volta o alarme normal. Se você acordar o aparelho antes do alarme, o alarme pendente é cancelado e o
aparelho continua acordado.

Este recurso é **somente para Kindle** por enquanto. Ele depende do alarme do relógio do aparelho, então só
funciona num aparelho real, não no emulador do KOReader. Nos outros aparelhos o item mostra "Scheduled wake-ups are
not available on this device" (ou a tradução) e fica desativado.

## Modo leitura (padrão)
A leitura move o jogo.
- A cada 5 páginas lidas você ganha 1 petisco, e os petiscos são o que você dá de comer ao monstrinho.
- Só contam avanços de 1 ou 2 páginas, com pelo menos 5 s entre elas. Virar rápido demais, voltar ou saltar páginas não conta.
- A primeira forma evolui com 30 páginas e a segunda com 80. Depois de 100 páginas na última, o monstrinho vai
  para o álbum e aparece um monstrinho de outra família.

## Modo Cuidado
Marque **MyFriendPet → Modo Cuidado (tempo e carinho)**. Tempo e cuidado movem o jogo, não as páginas.
- A comida é à vontade.
- Os prazos são 1, 3 e 3 dias (os dois últimos exigem bom cuidado para avançar).
- A evolução depende da idade e do cuidado. Uma média de 50% ou mais, que cuidar uma vez por dia garante, dá a
  forma boa. Menos que isso dá a forma indicada em `evolves_bad`.
- Ele vai embora depois de uns 4 dias sem comer, e o álbum guarda o que você descobriu. Ele só vai embora quando
  você abre o MyFriendPet, nunca durante uma atualização da tela de bloqueio.

Desmarque para voltar ao modo leitura.

## Álbum de famílias
Há seis famílias de três formas, mais a Gosma. O álbum mostra uma família por linha. O que ainda não foi descoberto
aparece como sombra. Famílias que você criar entram no sorteio (veja "Criar um monstrinho").
<p align="center">
  <img src="docs/images/album.png" width="360" alt="A tela de album do MyFriendPet no Kindle: exibindo na tela um monstro conhecido com detalhes e os desconhecidos como sombra">
  <br>
  <em>A tela de album: apenas um monstro encontrado.</em>
</p>

## Criar um monstrinho
Coloque o arquivo em `koreader/myfriendpet/` (criada no primeiro uso; sobrevive a atualizações do plugin).
Ele entra no álbum como sombra e pode aparecer como novo monstrinho. O plugin nunca modifica nem apaga
arquivos dessa pasta.

O nome do arquivo vira o id do monstro (`unicornio.png` ou `unicornio.txt` → Unicornio). Dá para criar de três
jeitos, em PNG, em texto ou com um GIF convertido (veja "Jeito 3: converter uma imagem ou GIF"), e todos são convertidos em 4 tons (preto, cinza escuro, cinza claro, branco). O maior
lado é 64 pixels. Uma pose sem desenho mostra um ícone pequeno ao lado do monstro.

### Nome e evolução
Chaves de metadados (em inglês), no topo de um arquivo `.txt`. Um PNG não tem metadados, então crie um `.txt` com o
mesmo nome do PNG, só com estas chaves:

    name: Unicórnio
    evolves_to: unicornio2
    evolves_with: 200
    evolves_days: 3
    evolves_bad: gosma

| Chave | Significado |
|---|---|
| `name` | Nome exibido |
| `evolves_to` | Nome do arquivo (sem extensão) da próxima forma |
| `evolves_with` | Modo leitura: páginas lidas nesta forma antes de evoluir. Sem `evolves_to` (forma final), é quantas páginas faltam até aparecer um novo monstrinho |
| `evolves_days` | Modo Cuidado: idade em dias antes de evoluir |
| `evolves_bad` | Modo Cuidado: forma que o monstrinho mal cuidado assume |

Quando existem um desenho `.txt` e um PNG com o mesmo nome, vale o desenho do `.txt`.

### Jeito 1: PNG
Desenhe no Piskel, Aseprite etc. e exporte uma **tira horizontal de quadros quadrados**, sem ampliar
(ex.: 5 quadros de 16x16 = 80x16), com fundo transparente:

| 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|
| normal | normal (animação) | feliz | dormindo | triste | comendo |

Só o quadro 1 é obrigatório. Veja os exemplos `monsters/tuquito.png` (um quadro só, 12x12), `tucanito.png` e
`tucano.png` (6 quadros de 16x16 cada). Os metadados ficam nos `.txt` com o mesmo nome.

### Jeito 2: texto
Copie `monsters/_template.txt`, renomeie sem o `_` e desenhe com `#`, `=`, `-`, `o` e `.`.
Coloque os metadados no topo do arquivo (veja o modelo). Os monstrinhos que acompanham o plugin usam este jeito.

Caracteres do desenho: `#` preto, `=` cinza escuro, `-` cinza claro, `o` branco, `.` (ou espaço) transparente.
Um desenho pode ter até 64x64. Arquivos cujo nome começa com `_` são modelos e não são carregados como monstros.

As poses são cabeçalhos entre colchetes, em inglês: `[normal]` (obrigatória), `[happy]` (feliz), `[sad]` (triste),
`[sleeping]` (dormindo) e `[eating]` (comendo). Repita uma pose para animá-la. Uma linha em branco encerra um
desenho. Veja `monsters/tucovo.txt`, que desenha só `[normal]`.

Uma chave desconhecida, uma pose desconhecida, um caractere inválido ou um quadro maior que 64x64 faz o
monstrinho não carregar. O erro vai para o log e aparece em "Monstrinhos com erro:", e o plugin continua funcionando.

### Jeito 3: converter uma imagem ou GIF
`scripts/convert_monster.py` transforma um GIF animado, ou 2 a 6 arquivos PNG, em um arquivo `.txt` de monstrinho. É uma
ferramenta de desenvolvedor, para o computador onde você cria o monstrinho. Ela não roda no KOReader e não faz parte do
zip do plugin. Precisa de Python 3 e Pillow:

    pip install pillow

A partir de um GIF animado (dois quadros distintos são mantidos como a pose `normal`):

    python scripts/convert_monster.py critter.gif --id critter --name Critter

A partir de vários PNG, um por pose, na ordem normal, normal, feliz, dormindo, triste, comendo
(2 a 6 arquivos, todos do mesmo tamanho):

    python scripts/convert_monster.py n1.png n2.png happy.png sleep.png --id critter \
        --evolves-to bigcritter --evolves-bad gosma --out monsters

Opções:

| Opção | Significado |
|---|---|
| `--id ID` | Obrigatória. Id do monstrinho, usado como nome do arquivo (letras, dígitos, `_` e `-`, começando por letra ou dígito) |
| `--name NAME` | Nome de exibição. Padrão: o id com a inicial maiúscula |
| `--evolves-to ID` | Id da próxima forma. Padrão: nenhuma |
| `--evolves-bad ID` | Id da forma que o monstrinho mal cuidado assume. Padrão: nenhuma |
| `--pages N` | Páginas necessárias para evoluir (`evolves_with`). Padrão: 80 |
| `--days N` | Dias necessários para evoluir no Modo Cuidado (`evolves_days`). Padrão: 3 |
| `--max N` | Maior lado em pixels, de 1 a 64. Padrão: 32 |
| `--out DIR` | Pasta de saída. Padrão: a pasta atual |
| `--force` | Substitui um arquivo existente. Sem ela a ferramenta se recusa |

A ferramenta remove um fundo sólido (ou mantém a transparência existente), detecta pixel art que foi ampliada e a
reduz ao tamanho real, corta todos os quadros na mesma caixa, reduz o desenho ao maior lado definido por `--max` e
mapeia cada pixel para um dos 4 tons. Ela valida tudo antes de gravar, então uma falha não deixa nenhum arquivo.

Copie o `.txt` gerado para `koreader/myfriendpet/`. O plugin nunca modifica essa pasta. Não desenhe nem converta
personagens de jogos, animes ou filmes. Use apenas arte sua.

## Idioma e tradução
O plugin segue o idioma configurado no KOReader. O inglês é o idioma base. O português do Brasil (pt-BR) vem
incluído como tradução. Para qualquer outro idioma o plugin mostra inglês. Trocar o idioma do KOReader vale
na próxima vez que o plugin montar uma tela ou menu.

### Adicionar uma tradução
As traduções ficam em `l10n/`:

    l10n/templates/koreader.pot    modelo com todos os textos em inglês
    l10n/pt_BR/koreader.po         tradução para o português do Brasil

O texto em inglês é a chave. Para adicionar um idioma, copie `koreader.pot` para `l10n/<idioma>/koreader.po` e
preencha cada `msgstr`. Mantenha os mesmos marcadores (`%s`, `%d`, `%%`) na mesma ordem do `msgid`. Um `msgstr`
vazio volta para o inglês. O arquivo deve ser UTF-8. A sintaxe aceita `msgid`, `msgstr`, textos em várias
linhas, comentários e os escapes `\n`, `\t`, `\r`, `\"` e `\\`. Entradas marcadas como `fuzzy` são ignoradas.
Hoje o plugin só mapeia os códigos do português do Brasil (`pt_BR`, `pt-BR`) para `l10n/pt_BR/`, então um novo
idioma também precisa de um pequeno mapeamento em `mfp_i18n.lua`.

## Para desenvolvedores
A velocidade da fome, do sono, da sujeira e as páginas por petisco ficam em `mfp_game.lua`.

`scripts/release.ps1` roda os testes (`busted`, a menos que se passe `-SkipTests`) e monta um zip com uma
pasta raiz `myfriendpet.koplugin`, mais um arquivo `.sha256`. O zip contém `_meta.lua`, `main.lua`, `COPYING`,
`README.md`, `README.pt-BR.md`, todos os `mfp_*.lua`, `monsters/` e `l10n/`. Testes, scripts e arquivos de steering ficam de fora.

`scripts/convert_monster.py` converte um GIF ou arquivos PNG em um `.txt` de monstrinho. Veja "Jeito 3: converter uma imagem ou GIF".
É uma ferramenta de desenvolvedor e não faz parte do zip do plugin.

## Status para outros plugins
Outros plugins do KOReader podem ler o monstrinho por `require("pluginshare").myfriendpet`. É um contrato público
para desenvolvedores. É somente leitura: ler nunca altera o save, não grava arquivo e não usa a rede.
Funciona com ou sem o MyFriendPet como papel de parede selecionado.

Exemplo: o [RandomImage](https://github.com/MarceloMachadoxD/randomimage.koplugin) 1.1.0 ou mais novo lê esse status e desenha o pet sobre a tela de descanso aleatória: o monstrinho, as quatro necessidades, a dica de evolução (`Evo 29%`) e a bateria.

<p align="center">
  <img src="docs/images/sleep-strip.jpg" width="360" alt="Tela de descanso de um Kindle com uma foto aleatória e, embaixo, a barra de status do RandomImage mostrando o gato do MyFriendPet, as quatro necessidades, a dica Evo 29 por cento e a bateria">
  <br>
  <em>O RandomImage lendo o status do pet. A captura usa a interface em inglês.</em>
</p>

`Plugin_Share.myfriendpet` é uma tabela com `version` e `getStatus`. Ela só existe depois que o MyFriendPet
iniciou, então uma entrada nula, um `getStatus` nulo e um resultado nulo significam "sem status". Confira se
`version` é 1 e trate um valor maior como sem status. Chame de forma defensiva:

    local share = require("pluginshare").myfriendpet
    local status = share and share.getStatus and share.getStatus()
    if not status or status.version ~= 1 then return end -- sem status

`getStatus()` devolve uma tabela nova a cada chamada, então alterá-la não afeta nada. Devolve nil quando ainda
não há monstrinho ou o estado não pode ser lido. Ignore campos que você não conhece.

### Campos
- `version`: versão do contrato, 1.
- `monster`: id do monstrinho. `name`: nome de exibição (o id quando o monstrinho não está carregado).
- `needs`: `fullness`, `happiness`, `energy` e `hygiene`, como inteiros de 0 a 100, projetados até agora.
  Usa arredondamento para baixo, então 29,9 aparece como 29.
- `energy`, `fullness`, `happiness`, `hygiene`: os quatro valores dentro de `needs`.
- `sleeping`: verdadeiro enquanto o monstrinho dorme.
- `departed`: só no Modo Cuidado, e falso nos outros casos. Informa apenas a marca que o jogo já salvou. Uma
  partida que o jogo ainda não aplicou não é informada.
- `pose`: `sleeping`, `sad`, `happy` ou `normal`.
- `phrase`: a frase de humor, traduzida para o idioma do KOReader.
- `needs_care`: verdadeiro quando `pose` é `sad`.
- `evolution`: previsão da próxima mudança de forma, ou nil quando o monstrinho não está carregado ou foi embora
  (Modo Cuidado). Contém:
  - `ready`: é uma previsão. Fica verdadeiro quando uma mudança está no ponto e aconteceria agora. A mudança em
    si só acontece no fluxo do jogo (uma página contada ou abrir o monstrinho), nunca por esta chamada. Pode
    continuar falso depois de passado o tempo, por exemplo no Modo Cuidado quando a família não tem forma para
    cuidado ruim.
  - `kind`: `evolve` (tem próxima forma) ou `new_monster` (fim da família).
  - `unit`: `pages` (modo leitura) ou `days` (Modo Cuidado).
  - `remaining`: páginas ou dias inteiros que faltam (arredondado para cima), nunca abaixo de 0.
  - `progress`: inteiro de 0 a 100, igual a 100 quando `remaining` é 0.
- `sprite`: o desenho da pose atual, ou nil. Tem `w` e `h` (no máximo 64) e `blocks`, uma lista de faixas
  horizontais `{ x, y, w, color }`. `x` e `y` começam em 0 e pixels transparentes não têm bloco.
  `color` é um inteiro de tom de cinza: `#` é 0, `=` é 102, `-` é 204 e `o` é 255. Nenhum objeto do KOReader é devolvido.
  - `icon`: só existe quando o monstrinho não tem desenho para a pose e há um ícone pequeno para ela (`sleeping`,
    `sad` ou `happy`). Tem `w`, `h` e `blocks` no mesmo formato. Desenhe perto do sprite, por exemplo no
    canto superior direito, como faz a tela do monstrinho. É nil em `normal` e em monstrinhos que desenham todas as poses.
  - `blocks`, `h`, `w`: descritos acima. `sprite` é nil para monstrinho sem quadro `normal`, monstrinho
    desconhecido, ou quando o quadro falha ao ser montado.

### Atualidade
Enquanto o plugin tem o monstrinho na memória (contou uma página ou você abriu o monstrinho nesta sessão), o
status usa esse estado. Senão, lê o save no disco. As necessidades e os dias do Modo Cuidado são sempre
projetados para a hora atual. As páginas nunca são projetadas, porque só a leitura as faz avançar.

### Versão
Adicionar um campo mantém `version`. Remover um campo, ou mudar o significado, o tipo ou a faixa de um campo, aumenta `version`.

## Portabilidade
O plugin não executa comandos de shell nem usa caminhos específicos de um aparelho. Ele usa somente as APIs do
próprio KOReader: `Device`, `UIManager`, `Screensaver`, `Device.wakeup_mgr`, `lfs` e `LuaSettings`. Assim ele não
depende do modelo do aparelho. O único recurso específico é a atualização com a tela bloqueada, que é somente para
Kindle e fica desligada nos outros aparelhos.

## Licença
MyFriendPet usa a mesma licença do KOReader, a **GNU AGPL, versão 3** (`AGPL-3.0-only`). O texto completo
está no arquivo [`COPYING`](COPYING). Os monstrinhos que acompanham o plugin são desenhos originais, sob a mesma licença.
Se for compartilhar o plugin com desenhos seus, evite personagens de jogos, animes ou filmes.

### Créditos
O ciclo de despertar da tela bloqueada (agendador, ciclo e configuração do intervalo) é adaptado do
[RandomImage](https://github.com/MarceloMachadoxD/randomimage.koplugin) (Marcelo Machado, AGPL-3.0-or-later).
O autor detém os direitos autorais dos dois plugins, e o MyFriendPet continua `AGPL-3.0-only`. A abordagem do
RandomImage foi inspirada no "Active Sleep" do [WeatherLockscreen](https://github.com/loeffner/WeatherLockscreen),
de Andreas Loesel (AGPL-3.0). Só essa ideia é reaproveitada, e o código não é copiado dele.
