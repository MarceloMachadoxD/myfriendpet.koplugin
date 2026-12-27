# MyFriend.PET para KOReader

## Instalar
Copie a pasta `myfriendpet.koplugin` para `koreader/plugins/` e reinicie o KOReader.
- Kobo: `.adds/koreader/plugins/`
- Kindle e PocketBook: `koreader/plugins` ou `applications/koreader/plugins`, conforme o aparelho
- Android: `/sdcard/koreader/plugins/`

Abra em **menu superior → Ferramentas → MyFriend.PET** (pode estar na segunda página ou em "Mais ferramentas").
Também dá para associar a um gesto (ação "MyFriend.PET").

## Jogar
- A bateria do aparelho aparece no canto superior esquerdo (na tela de descanso, o valor é o da última atualização).
- A cada 5 páginas lidas você ganha 1 petisco.
- Virar rápido demais (menos de 5 s), voltar ou saltar páginas não conta.
- Ele sente fome, sono e se suja com o tempo, mas nunca morre.

## Famílias e álbum
Há seis famílias de três formas, mais a Gosminha. No modo leitura, a primeira forma evolui com 30 páginas,
a segunda com 80 e, depois de 100 páginas na última, ela vai para o álbum e aparece um monstrinho de outra
família. No Modo Cuidado os prazos são 1, 3 e 3 dias (os dois últimos exigem bom cuidado para avançar).
O que ainda não foi descoberto aparece como sombra no álbum. Famílias que você criar entram no sorteio.

## Modo Cuidado
Marque **MyFriend.PET → Modo Cuidado**. A comida passa a ser à vontade, a evolução depende da idade e do
cuidado (média de 50% ou mais, que cuidar uma vez por dia garante, dá a forma boa; menos que isso, a `evolui_mal`) e ele vai embora depois de
uns 4 dias sem comer. Desmarcado, vale o modo leitura descrito acima.

## Tela de descanso
Marque **MyFriend.PET → Mostrar na tela de descanso**. Ao dormir, o aparelho mostra o monstrinho como ele
está naquele momento (imagem parada, sem botões). Desmarque para voltar à sua tela de descanso anterior.
Funciona onde o KOReader controla a tela de descanso, como Kobo e Kindle sem anúncios.
Em Android e PocketBook a opção fica desativada.

Em **Atualizar com a tela bloqueada** escolha 1, 2 ou 4 horas (padrão: desligado). O aparelho acorda,
redesenha o monstrinho e volta a dormir. Para com a bateria abaixo de 20%.
O horário aparece na tela como "Atualizado às".

## Criar um monstrinho
Coloque o arquivo em `koreader/myfriendpet/` (criada no primeiro uso; sobrevive a atualizações do plugin).
Ele entra no álbum como sombra e pode aparecer como novo monstrinho.

### Jeito 1: PNG
Desenhe no Piskel, Aseprite etc. e exporte uma **tira horizontal de quadros quadrados**, sem ampliar
(ex.: 5 quadros de 16x16 = 80x16), com fundo transparente:

| 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|
| normal | normal (animação) | feliz | dormindo | triste | comendo |

Só o quadro 1 é obrigatório. O nome do arquivo vira o nome do monstro (`unicornio.png` → Unicornio).
As cores são convertidas em 4 tons (preto, cinza escuro, cinza claro, branco).

### Jeito 2: texto
Copie `monstros/_modelo.txt`, renomeie sem o `_` e desenhe com `#`, `=`, `-`, `o` e `.`.

### Nome e evolução de um PNG
Crie um `.txt` com o mesmo nome do PNG, só com:

    nome: Unicórnio
    evolui_para: unicornio2
    evolui_com: 200
    evolui_dias: 3
    evolui_mal: gosma

`evolui_para` é o nome do arquivo (sem extensão) da próxima forma.

## Ajustar o jogo
Velocidade da fome, sono etc. e páginas por petisco: `mfp_game.lua`.

## Licença
MyFriend.PET usa a mesma licença do KOReader, a **GNU AGPL, versão 3** (`AGPL-3.0-only`). O texto completo
está no arquivo `COPYING`. Os monstrinhos que acompanham o plugin são desenhos originais, sob a mesma licença.
Se for compartilhar o plugin com desenhos seus, evite personagens de jogos, animes ou filmes.
