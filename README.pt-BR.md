# MyFriend.PET para KOReader
Read in English: [README.md](README.md)

O plugin foi testado somente no **Kindle de 10ª geração (2019, tela de 6")**. Ele pode funcionar em outros aparelhos, mas isso não foi verificado.

## Instalar
Copie a pasta `myfriendpet.koplugin` para `koreader/plugins/` e reinicie o KOReader.
- Kobo: `.adds/koreader/plugins/`
- Kindle e PocketBook: `koreader/plugins` ou `applications/koreader/plugins`, conforme o aparelho
- Android: `/sdcard/koreader/plugins/`

Abra em **menu superior → Ferramentas → MyFriend.PET** (pode estar na segunda página ou em "Mais ferramentas").
Também dá para associar a um gesto (ação "MyFriend.PET").

## Idioma
O plugin segue o idioma configurado no KOReader. O inglês é o idioma base. O português do Brasil (pt-BR) vem
incluído como tradução. Para qualquer outro idioma o plugin mostra inglês. Trocar o idioma do KOReader vale
na próxima vez que o plugin montar uma tela ou menu.

## Jogar
- A bateria do aparelho aparece no canto superior esquerdo (na tela de descanso, o valor é o da última atualização).
- A cada 5 páginas lidas você ganha 1 petisco.
- Virar rápido demais (menos de 5 s por página), voltar ou saltar páginas não conta.
- Ele sente fome, sono e se suja com o tempo, mas nunca morre.

## Famílias e álbum
Há seis famílias de três formas, mais a Gosma. No modo leitura, a primeira forma evolui com 30 páginas,
a segunda com 80 e, depois de 100 páginas na última, ela vai para o álbum e aparece um monstrinho de outra
família. No Modo Cuidado os prazos são 1, 3 e 3 dias (os dois últimos exigem bom cuidado para avançar).
O que ainda não foi descoberto aparece como sombra no álbum. Famílias que você criar entram no sorteio.

## Modo Cuidado
Marque **MyFriend.PET → Modo Cuidado (tempo e carinho)**. A comida passa a ser à vontade, a evolução depende
da idade e do cuidado (média de 50% ou mais, que cuidar uma vez por dia garante, dá a forma boa; menos que
isso dá a forma indicada em `evolves_bad`) e ele vai embora depois de uns 4 dias sem comer. Desmarcado, vale
o modo leitura descrito acima.

## Tela de descanso
Selecione **MyFriend.PET** em **Tela → Tela de descanso → Papel de parede** (em inglês: Screen → Sleep screen →
Wallpaper). Ao dormir, o aparelho mostra o monstrinho como ele está naquele momento (imagem parada, sem botões).
Selecione outro papel de parede para voltar a ele.
Funciona onde o KOReader controla a tela de descanso, como Kobo e Kindle sem anúncios.
Também funciona com o plugin RandomImage instalado: o MyFriend.PET é mais uma escolha na mesma lista.

### Atualizar com a tela bloqueada
Com o MyFriend.PET como papel de parede, **MyFriend.PET → Atualizar com a tela bloqueada** fica disponível. O
aparelho acorda por um alarme, redesenha o monstrinho e volta a dormir. Opções:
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

Atualizar com a tela bloqueada combina com o Modo Cuidado. Cada atualização conta o tempo que passou, então um
monstrinho com fome ou sujo aparece triste na tela de bloqueio. Ele só vai embora quando você abre o MyFriend.PET,
nunca durante uma atualização.

**Parar abaixo do nível de bateria** define a porcentagem de bateria abaixo da qual a atualização para (0 a 100,
padrão 20%).

Com o aparelho carregando, o alarme do relógio do aparelho não dispara. Nesse caso o plugin usa um temporizador
de software, impede o Kindle de suspender sozinho até ele disparar e ignora o limite de bateria. Ao desligar o
carregador, volta o alarme normal. Se você acordar o aparelho antes do alarme, o alarme pendente é cancelado e o
aparelho continua acordado.

Este recurso é **somente para Kindle** por enquanto. Nos outros aparelhos o item mostra "Scheduled wake-ups are not
available on this device" (ou a tradução) e fica desativado.

## Criar um monstrinho
Coloque o arquivo em `koreader/myfriendpet/` (criada no primeiro uso; sobrevive a atualizações do plugin).
Ele entra no álbum como sombra e pode aparecer como novo monstrinho. O plugin nunca modifica nem apaga
arquivos dessa pasta.

### Jeito 1: PNG
Desenhe no Piskel, Aseprite etc. e exporte uma **tira horizontal de quadros quadrados**, sem ampliar
(ex.: 5 quadros de 16x16 = 80x16), com fundo transparente:

| 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|
| normal | normal (animação) | feliz | dormindo | triste | comendo |

Veja os exemplos `monsters/tuquito.png` (um quadro só, 12x12), `tucanito.png` e `tucano.png` (6 quadros de 16x16 cada). Os metadados ficam nos `.txt` com o mesmo nome. Uma pose sem quadro mostra um ícone pequeno ao lado do monstro.
Só o quadro 1 é obrigatório. O nome do arquivo vira o id do monstro (`unicornio.png` → Unicornio).
As cores são convertidas em 4 tons (preto, cinza escuro, cinza claro, branco). O maior lado é 64 pixels.

### Jeito 2: texto
Copie `monsters/_template.txt`, renomeie sem o `_` e desenhe com `#`, `=`, `-`, `o` e `.`.
O nome e a evolução ficam no topo do próprio `.txt` (veja o modelo). Os monstrinhos que acompanham o plugin usam este jeito.

Caracteres do desenho: `#` preto, `=` cinza escuro, `-` cinza claro, `o` branco, `.` (ou espaço) transparente.
Um desenho pode ter até 64x64. Arquivos cujo nome começa com `_` são modelos e não são carregados como monstros.

As poses são cabeçalhos entre colchetes, em inglês: `[normal]` (obrigatória), `[happy]` (feliz), `[sad]` (triste),
`[sleeping]` (dormindo) e `[eating]` (comendo). Repita uma pose para animá-la. Uma linha em branco encerra um desenho. Uma pose que você não desenhar mostra um ícone pequeno ao lado do monstro (veja `monsters/ovotuco.txt`, que desenha só `[normal]`).

Chaves de metadados, no topo do arquivo (em inglês):

| Chave | Significado |
|---|---|
| `name` | Nome exibido |
| `evolves_to` | Nome do arquivo (sem extensão) da próxima forma |
| `evolves_with` | Páginas lidas nesta forma antes de evoluir. Sem `evolves_to` (forma final), é quantas páginas faltam até aparecer um novo monstrinho |
| `evolves_days` | Modo Cuidado: idade em dias antes de evoluir |
| `evolves_bad` | Modo Cuidado: forma que o monstrinho mal cuidado assume |

Uma chave desconhecida, uma pose desconhecida, um caractere inválido ou um quadro maior que 64x64 faz o
monstrinho não carregar. O erro vai para o log e aparece em "Monstrinhos com erro:", e o plugin continua funcionando.

### Nome e evolução de um PNG
Crie um `.txt` com o mesmo nome do PNG, só com as chaves de metadados:

    name: Unicórnio
    evolves_to: unicornio2
    evolves_with: 200
    evolves_days: 3
    evolves_bad: gosma

`evolves_to` é o nome do arquivo (sem extensão) da próxima forma. Quando existem um desenho `.txt` e um PNG
com o mesmo nome, vale o desenho do `.txt`.

## Adicionar uma tradução
As traduções ficam em `l10n/`:

    l10n/templates/koreader.pot    modelo com todos os textos em inglês
    l10n/pt_BR/koreader.po         tradução para o português do Brasil

O texto em inglês é a chave. Para adicionar um idioma, copie `koreader.pot` para `l10n/<idioma>/koreader.po` e
preencha cada `msgstr`. Mantenha os mesmos marcadores (`%s`, `%d`, `%%`) na mesma ordem do `msgid`. Um `msgstr`
vazio volta para o inglês. O arquivo deve ser UTF-8. A sintaxe aceita `msgid`, `msgstr`, textos em várias
linhas, comentários e os escapes `\n`, `\t`, `\r`, `\"` e `\\`. Entradas marcadas como `fuzzy` são ignoradas.
Hoje o plugin só mapeia os códigos do português do Brasil (`pt_BR`, `pt-BR`) para `l10n/pt_BR/`, então um novo
idioma também precisa de um pequeno mapeamento em `mfp_i18n.lua`.

## Compatibilidade
Testado somente no Kindle de 10ª geração. Kobo, PocketBook e Android não foram testados. O despertar com a
tela bloqueada existe só no Kindle, depende do RTC do aparelho e só funciona num aparelho real, não no emulador do KOReader.

## Ajustar o jogo
Velocidade da fome, do sono, da sujeira e páginas por petisco: `mfp_game.lua`.

## Release
`scripts/release.ps1` roda os testes (`busted`, a menos que se passe `-SkipTests`) e monta um zip com uma
pasta raiz `myfriendpet.koplugin`, mais um arquivo `.sha256`. O zip contém `_meta.lua`, `main.lua`, `COPYING`,
`README.md`, `README.pt-BR.md`, todos os `mfp_*.lua`, `monsters/` e `l10n/`. Testes, scripts e arquivos de steering ficam de fora.

## Licença
MyFriend.PET usa a mesma licença do KOReader, a **GNU AGPL, versão 3** (`AGPL-3.0-only`). O texto completo
está no arquivo `COPYING`. Os monstrinhos que acompanham o plugin são desenhos originais, sob a mesma licença.
Se for compartilhar o plugin com desenhos seus, evite personagens de jogos, animes ou filmes.

### Créditos
O ciclo de despertar da tela bloqueada (agendador, ciclo e configuração do intervalo) é adaptado do
[RandomImage](https://github.com/MarceloMachadoxD/randomimage.koplugin) (Marcelo Machado, AGPL-3.0-or-later).
O autor detém os direitos autorais dos dois plugins, e o MyFriend.PET continua `AGPL-3.0-only`. A abordagem do
RandomImage foi inspirada no "Active Sleep" do [WeatherLockscreen](https://github.com/loeffner/WeatherLockscreen),
de Andreas Loesel (AGPL-3.0). Só essa ideia é reaproveitada, e o código não é copiado dele.
