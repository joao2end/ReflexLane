# Reflex Lane — Documento de design

Resumo legível do jogo. O histórico de cada decisão (com data e motivo) está em [`decisoes.md`](decisoes.md); os números `D-0xx` apontam para lá. Ao aceitar uma decisão nova, atualize a seção correspondente aqui.

## Visão

Reflex Lane é um treinador de mecânicas de MOBA para uso pessoal. Ele isola habilidades do LoL em partidas curtas; desde a D-114 só existe o modo Kiting (submodos Misto, Range, Melee e Survivor, D-096), com controles idênticos ao LoL, para treinar memória muscular e reflexo. Não é um clone: personagens, arte e mundo são originais.

**Pilares**

1. **Resposta imediata.** Input sem atraso e FPS estável acima de tudo (D-002).
2. **Treino honesto.** Regras claras, resultado mensurável, dificuldade previsível por nível (D-010, D-136).
3. **Partidas curtas.** No máximo 5 minutos (D-008).
4. **Identidade própria.** Criaturas abstratas elementais, legíveis num relance (D-013).

## Plataforma e tecnologia

- Godot 4.7.2, GDScript, Windows (D-001). Renderer Forward+.
- Câmera isométrica fixa sobre a arena (D-003).

- Vídeo (D-139): abre com VSync mailbox e limite de quadros (dobro da taxa do monitor, mínimo 120); opção nas Opções gráficas para desligar.
- Métricas de desempenho (D-150): o jogo grava por sessão um arquivo JSONL em `user://logs/metricas/` (linha por segundo com FPS, p95/p99, divisão do quadro CPU/GPU, draw calls, memória, contadores, eventos e contexto; linha própria para cada engasgo; cabeçalho com a máquina). Ligado por padrão, opção nas Opções para desligar; `scripts/metricas.ps1` resume a última sessão.

## Controles (D-004)

| Tecla | Ação |
| --- | --- |
| Clique direito | Mover até o ponto / atacar o alvo clicado |
| A + clique esquerdo | Attack-move (ataca o inimigo mais próximo do cursor) |
| Q, W, E, R | Habilidades |
| D, F | Flash e Curar (D-032) |
| S | Parar (D-033) |
| Espaço (segurado) | Centraliza a câmera no personagem (D-033) |

Kit do jogável (D-031): mecânicas da Vayne com nomes e visual originais. Q rolamento + ataque fortalecido; W ativo "Correnteza" = +40% de velocidade por 2 s (D-069); passiva inata: 3 acertos seguidos = dano verdadeiro; E empurrão que atordoa na parede; R bônus de dano e invisibilidade no Q.

Os bindings ficam no Input Map do projeto, nunca hardcoded.

Feedback de comando (D-155): cursor próprio do jogo (seta creme e verde-folha; mira quente sobre um inimigo e com o A armado; padrão no menu e na pausa) e um marcador curto no chão no ponto do clique, assentado no relevo: verde-folha para mover, quente/vermelho para atacar (segue o inimigo clicado). Um marcador por vez; opção nas Opções para desligar o marcador.

## Modos da v1 (D-005)

### Kiting (D-006, D-023, D-024, D-025)
- O jogador enfrenta inimigos que o perseguem e atacam.
- **Sucesso**: não tomar nenhum acerto enquanto se move e ataca (stutter-step / orb-walk).
- **Acerto** = qualquer dano inimigo: ataque básico, projétil ou habilidade (D-025).
- **Fases**: a fase n tem n inimigos, de 1 a 5 (D-024).
- Tomou acerto: a fase recomeça do estado inicial, inclusive posição e vida do personagem (D-023, D-037).
- Fim: venceu a fase 5 ou 5 minutos.
- **Melhorias (D-133, D-157)**: velocidade de ataque, velocidade de movimento e redução de recarga caem dos monstros (chance baixa) e dos chefes (garantido) e viram pilhas permanentes até o fim da partida, com retorno decrescente e teto por atributo (+18% movimento, +25% ataque, −22% recarga); reiniciar a fase mantém as pilhas, partida nova começa sem elas.

### Farm (D-007, D-027) — removido pela D-077
- Waves de minions chegam pela lane e tomam **dano progressivo** de outros inimigos (como minions e torre adversários).
- Uma wave de 6 minions a cada 30 segundos (D-027).
- O jogador precisa dar o último golpe (last hit) para ganhar CS.
- Fim: 5 minutos.

## Dificuldade por nível (D-010, D-011, D-029, D-136)

O jogador escolhe a dificuldade antes da partida entre 4 níveis; a dificuldade é fixa. Não há elos, nota nem progressão: o menu lembra a última escolha.

| Nível | Jogador | Inimigos | Marcadores de alcance |
| --- | --- | --- | --- |
| Fácil | Forte | Fracos, lentos | Visíveis |
| Médio | Normal | Normais | Visíveis |
| Difícil | Normal | Mais rápidos e agressivos | Visíveis |
| Expert | Mais fraco | Fortes | Invisíveis |

Os níveis vivem em `game/data/dificuldades.tres`; cada um usa os números de uma linha da tabela interna de calibração `game/data/elos.tres` (Fácil = bronze, Médio = ouro, Difícil = diamante, Expert = desafiante), nunca espalhados no código e nunca mostrados ao jogador. Os valores são ajustados por testes de balanceamento automatizados (D-029): o robô típico de cada nível vence o próprio nível na faixa, vence menos o nível acima e o robô perfeito vence o Expert. O Survivor independe do nível (usa os números do Médio).

## Progressão entre partidas (D-116, D-158, D-161)

Inspirada no Megabonk só na mecânica (nomes, arte e números próprios). Plano em 4 fases (D-158):

1. **Pérolas, missões e loja (fase 1).** Cada partida rende **Pérolas** (moeda permanente) por fases vencidas, abates, chefes, tempo no Survivor e vitória, com multiplicador por dificuldade (Fácil 0,8; Médio 1; Difícil 1,3; Expert 1,6; Survivor 1); uma partida média dá ≈60. São 30 missões (abates, chefes, sem dano, vencer com cada armadura e arma, dificuldade, submodos): concluir uma **libera** a peça na **Loja** (ou dá Pérolas) e comprar **desbloqueia** de vez. A montagem começa com **1 espaço de arma**; o 2º é liberado com 5 missões e o 3º com 15, comprados na Loja. A primeira peça custa 2–3 partidas médias. O resultado mostra as Pérolas ganhas e as missões concluídas. Quem já jogava antes da D-158 mantém o que as missões tinham liberado e o 2º espaço.
2. **Experiência e nível na partida (fase 2):** escolha 1 de 3 (arma nova, melhoria de arma, tomo de atributo); as melhorias da D-157 viram tomos.
3. **Itens passivos com raridade (fase 3):** os inimigos mortos pela heroína soltam **ouro da partida** (só da partida, não é Pérola) e, com chance pequena, um item passivo; **elites** (mais vida, maiores, com anel âmbar) soltam baú grátis com chance alta e o **chefe** solta baú grátis garantido (Incomum ou melhor). Há 8 **baús** espalhados no mapa, pagos com o ouro (20 de ouro, ×1,35 a cada baú pago aberto), abertos de perto com **G** (Interagir, remapeável) ou clique. São 20 itens em 4 raridades (Comum creme, Incomum folha, Raro água fosca, Lendário âmbar), com efeitos que se somam até um teto por atributo (5 únicos por partida); a sorte melhora a raridade. 10 começam liberados e 10 entram na Loja (missão de Pérolas libera, Pérolas compram). O HUD mostra o ouro e a lista de itens no canto inferior direito; a pressão dos inimigos conta as pilhas de item.
4. **Seletor do sorteio (fase 4):** tirar do sorteio o que o jogador não quer.

Na Loja e na Montagem cada peça mostra uma imagem quadrada (D-162): miniatura pré-renderizada do próprio modelo 3D (arma, armadura vestida na heroína, item), ícone simples para espaços de arma e Seletor; peça travada fica apagada. A Montagem fica nos 45% da largura (heroína à direita); a Loja usa a largura toda para caber as 22 peças com imagem.

**Eventos na partida (D-161).** Cada partida sorteia 4–6 eventos de mapa pela semente (longe do início e entre si, ativados de perto e com G quando precisa): Círculo da Maré (6 s dentro do anel = carta; dourado = item raro), Altar da Cobiça (+25 de ouro, inimigos +5% até o fim), Poço Calmo (puxa os orbes), Estátua Antiga (carta + item grátis), Selo do Chefe (próximo chefe mais forte, escolta maior, 2 baús), Desafio da Formação (formação de elite: 40 s sem dano = item raro) e Mercador da Névoa (só à noite, 3 itens por ouro). Em parte das partidas a primeira noite é de Lua Cheia: inimigos mais escondidos na sombra e experiência em dobro. Alerta no HUD e marcador no mundo; números em `data/eventos.tres`.

## Resultado (D-136; substitui a pontuação por elo da D-009/D-036)

O resultado da partida mostra a dificuldade jogada, as fases vencidas, os reinícios, a duração e o tempo; não há nota. Desde a D-158 mostra também as Pérolas ganhas e as missões concluídas na partida. O histórico lista as últimas partidas com o nível jogado (saves antigos aparecem com o nível equivalente ao elo jogado: ferro a prata = Fácil, ouro e platina = Médio, esmeralda a mestre = Difícil, grão-mestre e desafiante = Expert).

## Arte e animação (D-013, D-014, D-015)

Resumo; detalhes em [`arte.md`](arte.md). Criaturas abstratas futuristas de gosma, cristal e planta, um personagem por elemento, baixo detalhe e silhueta única. Personagens e minions em destaque, efeitos discretos mas legíveis. Animações obrigatórias. Modelados do zero no Blender via Python. Elenco v1 (D-030): 1 jogável, 2 tipos de inimigo e minions. Materiais por elemento (D-035): água = gosma, terra e luz = cristal, natureza = planta, vazio = gosma + cristal. Paleta aprovada (D-019). Som na v1 (D-034).

### Mundo do Kiting (D-107, D-115, D-117)

Mundo aberto de ≈250 × 250 m gerado por semente (D-115), com relevo natural (D-117): colinas, vales e rampas lisas; declive até ≈28° é andável, acima é encosta ou penhasco. Rios correm no fundo dos vales e se cruzam por vaus e pontes. O relevo tapa a visão (topos e penhascos escondem o que está atrás), e o início também pode ter declive leve. Vegetação e rochas nascem por regras de tipo de terreno, altura, declive e distância da água, aleatórias e sem grade. Cor do chão varia com altura, declive e umidade; o chão andável usa a textura fotográfica Coast Sand Rocks 02 (Poly Haven, CC0) na escala do mundo, com a repetição quebrada e o albedo escurecido para o estilo A, e a claridade de dia fica numa faixa normal (D-149). Desde a D-151 o chão mescla essa base com outros tipos de terreno fotográficos (lama nas partes baixas e margens, folhas perto dos bosques, chão pedregoso nas trilhas e perto das rochas, chão queimado em manchas raras perto das ruínas), com transições suaves, e as pedras, penhascos e ruínas usam texturas de rocha (Rock Wall 17 e Marble Rock 02 nas laterais, Aerial Rocks nos topos, Defense Wall 02 nas ruínas) em projeção triplanar, mescladas pelo mundo. Desde a D-154 as rochas, os penhascos e as pedras do mundo aberto deixam de ser modelos low-poly (Kenney/Quaternius) e passam a ser rochas escaneadas do Poly Haven (CC0), reduzidas no Blender com o normal assado do original, com a cor do shader das rochas da D-151 misturada ao albedo escaneado de cada pedra (o musgo das rochas com musgo continua verde).

Mundo aberto de ≈250 × 250 m gerado por semente (D-115), com relevo natural (D-117): colinas, vales e rampas lisas; declive até ≈28° é andável, acima é encosta ou penhasco. Rios correm no fundo dos vales e se cruzam por vaus e pontes. O relevo tapa a visão (topos e penhascos escondem o que está atrás), e o início também pode ter declive leve. Vegetação e rochas nascem por regras de tipo de terreno, altura, declive e distância da água, aleatórias e sem grade. Cor do chão varia com altura, declive e umidade; o chão andável usa a textura fotográfica Coast Sand Rocks 02 (Poly Haven, CC0) na escala do mundo, com a repetição quebrada e o albedo escurecido para o estilo A, e a claridade de dia fica numa faixa normal (D-149). Desde a D-151 o chão mescla essa base com outros tipos de terreno fotográficos (lama nas partes baixas e margens, folhas perto dos bosques, chão pedregoso nas trilhas e perto das rochas, chão queimado em manchas raras perto das ruínas), com transições suaves, e as pedras, penhascos e ruínas usam texturas de rocha (Rock Wall 17 e Marble Rock 02 nas laterais, Aerial Rocks nos topos, Defense Wall 02 nas ruínas) em projeção triplanar, mescladas pelo mundo. Desde a D-152 a vegetação do mundo aberto (árvores, arbustos, grama, plantas, juncos e tocos) é realista, gerada dos modelos e texturas do Poly Haven (cartas com alfa recortado e malhas reduzidas com normal assada), no mesmo orçamento de desenho, sem os modelos low-poly lisos.

Mundo aberto de ≈250 × 250 m gerado por semente (D-115), com relevo natural (D-117): colinas, vales e rampas lisas; declive até ≈28° é andável, acima é encosta ou penhasco. Rios correm no fundo dos vales e se cruzam por vaus e pontes. O relevo tapa a visão (topos e penhascos escondem o que está atrás), e o início também pode ter declive leve. Vegetação e rochas nascem por regras de tipo de terreno, altura, declive e distância da água, aleatórias e sem grade. Cor do chão varia com altura, declive e umidade; o chão andável usa a textura fotográfica Coast Sand Rocks 02 (Poly Haven, CC0) na escala do mundo, com a repetição quebrada e o albedo escurecido para o estilo A, e a claridade de dia fica numa faixa normal (D-149). Desde a D-151 o chão mescla essa base com outros tipos de terreno fotográficos (lama nas partes baixas e margens, folhas perto dos bosques, chão pedregoso nas trilhas e perto das rochas, chão queimado em manchas raras perto das ruínas), com transições suaves, e as pedras, penhascos e ruínas usam texturas de rocha (Rock Wall 17 e Marble Rock 02 nas laterais, Aerial Rocks nos topos, Defense Wall 02 nas ruínas) em projeção triplanar, mescladas pelo mundo. Desde a D-153 as pontes são de tábuas de madeira (Old Planks 02 e Brown Planks 05, com vigas e guarda-corpo) ou de pedra (Mossy Stone Wall), os vaus usam pedras escaneadas do Poly Haven e as ruínas são colunas, obeliscos e muros de pedra lavrada com mais detalhe.

Água (D-156): rios, vaus e água parada (borda funda e "poços") ganham uma superfície de água na altura da água do gerador, com um material só: normal animado em duas camadas (nos rios a primeira segue o fluxo da nascente para a foz e a segunda corre de lado; na água parada quase param), cor por profundidade (rasa translúcida mostrando o leito de lama e pedras, funda escura), fresnel e reflexo do céu do ciclo de dia e noite, brilho do sol e da lua contido e espuma suave na margem e nas pedras dos vaus. Mapas de normal gerados por ruído; nada muda em onde se anda.

### Armadura vestida (D-159)

A heroína veste a armadura escolhida na montagem (D-116): peças presas aos ossos (peitoral, ombreiras, braçadeiras, caneleiras, cinto e capuz/elmo ou capa conforme o tema) que acompanham as animações, com materiais realistas foscos e sem neon. Cada armadura tem silhueta e cor próprias, distinguíveis de cima e na montagem: Traje da Maré (couro escamado azul-petróleo, capa e capuz), Vento (couro claro, leve e assimétrico), Pedra (placas largas, elmo) e Relâmpago (metal escuro e cobre, elmo com crista). As peças não cobrem a arma nem a barra de vida, e o anel antigo da cintura virou o emblema do cinto, na cor da armadura.

### Quedas legíveis (D-163)

Tudo o que cai dos monstros parece o que é, de cima e de perto. Armas: o modelo da mão em tamanho legível (maior lado ≥ 48 px na câmera em 1080p, em todo o giro) deitado ou girando sobre um pedestal baixo, com silhuetas diferentes entre si. Melhorias: o objeto do efeito (bota/pena para velocidade, lâmina ou pedra de amolar para ataque, ampulheta para recarga) sobre o pedestal, com um símbolo no topo legível de cima, na cor da melhoria. Tomos (cartas da subida de nível): livros com capa de cor e símbolo próprios. Itens passivos da fase 3: o modelo e o símbolo do item, com o pedestal ou anel na cor da raridade. Orbes de experiência e moedas de ouro: pequenos, sem pedestal nem símbolo, cores distintas (a moeda é dourada). O anel e o brilho ficam no chão e fracos, sem engolir o modelo; materiais realistas, foscos e sem neon, no orçamento de triângulos e draws.

### Menu principal (D-122, D-145)

O menu fica sobre o fundo vivo da clareira, com a heroína em destaque no lado direito. À esquerda, uma coluna na linguagem do HUD da D-137: título "REFLEX LANE" creme, painel musgo translúcido com seletores segmentados de submodo, duração e dificuldade, "Jogar" verde-folha em destaque e os botões Histórico, Controles, Opções e Sair discretos numa linha abaixo. Sem neon nem ciano/roxo; navegável por teclado; legível em 1280×720 e 1920×1080.

## Modos futuros (D-012)

- ~~Combos~~ (removido pela D-077).
- ~~Controle de wave~~ (removido pela D-077).

## Questões abertas

Perguntar ao usuário antes de implementar; ao decidir, registre em `decisoes.md`.

Nenhuma no momento.
