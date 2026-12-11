# BSCP Cheat Sheet — Revisão

> Material de reconhecimento para a prova do Burp Suite Certified Practitioner (BSCP).
> Baseado no conteúdo oficial do PortSwigger Web Security Academy.
> **Sem payloads prontos** — o objetivo é reconhecer o padrão e saber o fluxo de ataque; os payloads testados ficam nas suas próprias notas de lab.

---

## 🌐 Server-Side Request Forgery (SSRF)

### Sinais de identificação (o que te faz suspeitar)

- Qualquer funcionalidade onde o **servidor busca dados de uma URL que você, de alguma forma, influencia** — ex: checagem de estoque, preview de link, importação de feed/avatar via URL, webhook, geração de PDF/thumbnail a partir de uma URL.
- Parâmetro que contém uma **URL completa** (`stockApi=http://...`) — é o caso óbvio e mais fácil de achar.
- Parâmetro com **apenas hostname ou apenas path**, que depois é concatenado no servidor para montar a URL final — ataque mais limitado (parcial), mas ainda existe.
- **Upload ou submissão de dados em formato XML** — abre a porta pro SSRF via XXE (DTD externo apontando para URL interna).
- Aplicações que fazem **tracking de analytics no backend**, lendo o header `Referer` e "visitando" a URL encontrada ali — vetor escondido, raramente visível na UI.
- Funcionalidade que retorna erro de rede ("connection refused", "timeout", "invalid host") ao você tentar uma URL claramente inválida — mostra que o servidor realmente tentou se conectar.
- Campo de **URL de redirecionamento** em outro fluxo da aplicação que pode ser abusado como trampolim (open redirect existente na mesma aplicação).

### Fluxo de decisão

1. **Identifique o vetor**: ache qualquer requisição onde dados venham de outro endpoint controlado por URL, hostname ou path fornecido pelo usuário.
2. **Teste contra o próprio servidor primeiro**: tente redirecionar a requisição para `localhost`/`127.0.0.1` (ou a porta/path administrativo que você já tenha mapeado). Esse é o ataque "contra o servidor" — explora que requisições vindas da própria máquina muitas vezes pulam o controle de acesso.
3. **Teste contra outros sistemas internos**: se o primeiro passo não achar nada óbvio, tente faixas de IP privado (`192.168.x.x`, `10.x.x.x`, `172.16-31.x.x`) e varra portas comuns com Intruder, olhando diferença de status code/tamanho de resposta/tempo.
4. **Se a resposta não volta pro front-end (blind)**: pare de esperar ver dados. Use **Burp Collaborator** para confirmar a interação (DNS lookup e/ou HTTP). Se só o DNS lookup aparecer e nenhuma requisição HTTP, normalmente é porque o firewall interno bloqueia a saída HTTP mas permite DNS — ainda assim confirma que o SSRF existe.
5. **Se houver filtro de input**: identifique se é blacklist ou whitelist antes de tentar qualquer bypass — a estratégia muda bastante entre os dois (veja "pegadinhas" abaixo).
6. **Se a URL permitida for restrita a um domínio específico**: verifique se esse domínio tem algum **open redirect** que você possa encadear — a validação passa (é o domínio certo), mas o redirecionamento final leva pro alvo interno.
7. **Sempre reavalie o impacto**: um SSRF contra o servidor pode já te dar acesso administrativo completo; um SSRF contra sistema interno pode expor metadata de cloud, painel de monitoramento, ou serviço sem autenticação.

### Encadeamentos

- **SSRF via XXE**: um parser XML que resolve entidades externas é, na prática, um SSRF embutido no formato de dados — qualquer XML input merece ser testado pros dois lados.
- **SSRF via Referer header**: conecta com analytics/tracking server-side — vetor que você só acha se pensar em testar headers, não só parâmetros do corpo.
- **SSRF bypass via open redirect**: usa uma vulnerabilidade de redirecionamento já existente na aplicação como trampolim — pensar nisso ajuda também a identificar onde há open redirects "inofensivos" que na verdade escalam.
- **Blind SSRF → RCE**: se você conseguir fazer o servidor se conectar a um host que você controla, e abusar de uma falha no client HTTP do servidor (parsing de resposta malformada), pode escalar para execução remota de código — cenário avançado, mas é o tipo de "virada" que a prova gosta de testar.
- **SSRF para metadata de cloud**: embora não seja o foco direto da Academy, é um padrão mental importante — serviços internos sem autenticação (painéis, metadata endpoints) são o alvo típico de "outros sistemas back-end".

### Pegadinhas da Academy

- **Blacklist** (bloqueia `127.0.0.1`, `localhost`, `/admin`): pode ser contornada com representações alternativas de IP (decimal, octal, `127.1`), domínio próprio que resolve para `127.0.0.1`, ofuscação via URL encoding/variação de case, ou redirecionamento (inclusive trocando `http:` por `https:` no meio do redirect).
- **Whitelist** (só aceita início ou presença de um domínio esperado): explora inconsistência de parsing de URL — credenciais embutidas antes do host com `@` (`https://expected-host:fakepass@evil-host`), fragmento com `#` (`https://evil-host#expected-host`), ou subdomínio malicioso sob o domínio esperado (`https://expected-host.evil-host`). Dá pra combinar essas técnicas.
- **Double URL encoding**: se o código do filtro decodifica diferente do código que faz a requisição de fato, pode abrir brecha — sempre vale testar encoding duplo quando a filtragem parece "esperta".
- **DNS lookup sem HTTP subsequente no Collaborator não significa que não há SSRF** — geralmente é bloqueio de rede na camada HTTP, não ausência da vulnerabilidade.
- Parâmetros com **apenas parte da URL** (hostname ou path) ainda são SSRF, só que com superfície de exploração mais limitada — não descarte só porque você não controla a URL inteira.

### Se travar

- [ ] Já tentou localhost/127.0.0.1 em todas as representações alternativas (decimal, octal, `127.1`)?
- [ ] Testou o filtro com os truques de whitelist bypass (`@`, `#`, subdomínio)?
- [ ] Verificou se existe open redirect em algum outro endpoint da mesma aplicação pra encadear?
- [ ] Testou o header `Referer` em endpoints que parecem ter analytics/tracking?
- [ ] Configurou o Burp Collaborator e esperou o tempo suficiente pra ver DNS e/ou HTTP?
- [ ] Varreu IPs privados comuns e portas conhecidas com Intruder, comparando status code/tamanho/tempo?
- [ ] Esse endpoint aceita XML? Testou SSRF via XXE também?

---

*Fontes: PortSwigger Web Security Academy — [SSRF](https://portswigger.net/web-security/ssrf), [Blind SSRF vulnerabilities](https://portswigger.net/web-security/ssrf/blind), [URL validation bypass cheat sheet](https://portswigger.net/web-security/ssrf/url-validation-bypass-cheat-sheet). Conteúdo reescrito e reorganizado para fins de estudo; não é cópia do material original.*
