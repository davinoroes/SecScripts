# BSCP Cheat Sheet — Revisão

> Material de reconhecimento para a prova do Burp Suite Certified Practitioner (BSCP).
> Baseado no conteúdo oficial do PortSwigger Web Security Academy.
> **Sem payloads prontos** — o objetivo é reconhecer o padrão e saber o fluxo de ataque; os payloads testados ficam nas suas próprias notas de lab.

---

## 💉 SQL Injection

### Sinais de identificação (o que te faz suspeitar)

- Qualquer parâmetro (query string, body, header, cookie) que pareça **filtrar, ordenar ou buscar** dados no banco (`category`, `id`, `sort`, `search`, `TrackingId` em cookie).
- **Erro de sintaxe SQL ou erro 500** ao enviar uma aspa simples (`'`), e o erro some ao enviar duas (`''`).
- Mudança de comportamento (conteúdo, tamanho da resposta, status code) ao injetar operadores lógicos/aritméticos no parâmetro.
- Parâmetros usados em **`ORDER BY`** (geralmente aceitam número de coluna, não só nome) — comportamento clássico de SQLi nessa cláusula é diferente do WHERE.
- Funcionalidades onde a **resposta não muda visualmente**, mas o tempo de resposta varia conforme o input — candidato a blind/time-based.
- Dado que você enviou em um formulário **reaparece depois, em outro contexto** (ex: um "nome" que você digitou aparece num e-mail de notificação, relatório, painel admin) — candidato a **second-order SQLi**.
- Mensagens de erro verbosas do banco revelando nome da tecnologia (MySQL, Oracle, PostgreSQL, SQL Server) — define toda a sintaxe que você vai usar depois.

### Fluxo de decisão

1. **Confirme a injeção** com o teste clássico: aspa simples quebra, aspa dupla (escapada) não quebra. Depois teste comentário (`--`, `#` conforme o banco) e operadores booleanos (`OR 1=1` vs `OR 1=2`) para confirmar que você controla a lógica da query.
2. **Identifique o banco** (MySQL, PostgreSQL, Oracle, SQL Server) — isso muda sintaxe de comentário, concatenação de string e funções. Use o cheat sheet oficial da Academy como referência de sintaxe por banco.
3. **Classifique o tipo de SQLi** antes de seguir:
   - **In-band (a resposta mostra dados)** → vá de UNION attack.
   - **Blind sem diferença visual, mas com diferença de conteúdo/condição** → use condições booleanas para extrair dado por dado.
   - **Blind sem diferença nenhuma na resposta** → use time-based (`SLEEP`/`WAITFOR DELAY` conforme o banco).
   - **Sem resposta nenhuma observável, nem tempo** → considere OAST/out-of-band (DNS lookup via Burp Collaborator).
4. **Se for UNION attack**: primeiro determine o número de colunas (via `ORDER BY` incremental ou `UNION SELECT NULL,NULL,...`), depois determine quais colunas aceitam string (para poder extrair texto), depois monte a extração de schema → tabelas → colunas → dados.
5. **Se for blind booleano**: automatize com Intruder/Burp Scanner, extraindo caractere por caractere (`SUBSTRING`/`SUBSTR` + comparação) até montar a string completa (nome de usuário, hash de senha etc.).
6. **Se for time-based**: meça a baseline de tempo de resposta antes de confiar no delay, porque conexões lentas dão falso positivo.
7. **Sempre reteste em outras cláusulas** além do WHERE: `ORDER BY`, `INSERT`, `UPDATE`, nome de tabela/coluna dinâmico — a lógica de exploração muda (ex: em `ORDER BY` você não pode usar subquery da mesma forma que no WHERE).
8. **Verifique second-order**: se um campo parece "limpo" no input direto, teste se ele é armazenado e reutilizado em outro fluxo (relatório, e-mail, painel) onde a sanitização pode não ter sido aplicada.

### Encadeamentos

- **SQLi em login** → bypass de autenticação direto (geralmente vira acesso de admin sem senha).
- **UNION attack bem-sucedido** → extração de credenciais de outras tabelas → pode levar a tomada de conta de admin (access control vertical).
- **SQLi com privilégio de leitura de arquivo** (dependendo do banco, ex: `LOAD_FILE` no MySQL) → conecta direto com o estágio 3 da prova (leitura de arquivo sensível).
- **SQLi para RCE** (stacked queries, `xp_cmdshell` no SQL Server, UDFs no MySQL) → é o cenário mais avançado, geralmente usado como atalho para o objetivo final do exame.
- **Blind SQLi sem resposta observável** → conecta com a técnica de OAST, que também é usada em SSRF e XXE — vale lembrar esse padrão de pensamento (exfiltração fora de banda).

### Pegadinhas da Academy

- Nem toda injeção aparece no parâmetro óbvio — **cookies de tracking/analytics** são um vetor clássico escondido.
- Em `ORDER BY`, você **não pode usar subqueries da mesma forma** que no WHERE — a sintaxe de condicional muda (ex: usar `CASE WHEN` em vez de `AND`).
- O número de colunas no UNION attack **precisa bater exatamente**, e os **tipos de dados também** (um UNION attack falha se você tentar colocar string numa coluna numérica).
- Diferenças de comentário por banco: `--` precisa de espaço depois em alguns bancos (`-- `), `#` funciona só em MySQL, Oracle não tem `#` nem sempre aceita `--` da mesma forma.
- Em bancos como Oracle, **toda consulta UNION precisa de um `FROM`** (geralmente `FROM dual`), diferente de MySQL/PostgreSQL.
- **Rate limiting ou WAF** pode mascarar um SQLi time-based real — sempre valide com múltiplas amostras de tempo antes de confiar no resultado.

### Se travar

- [ ] Já testou o parâmetro em todas as cláusulas possíveis (WHERE, ORDER BY, INSERT, nome de coluna/tabela dinâmico)?
- [ ] Já tentou identificar o banco de dados antes de insistir numa sintaxe específica?
- [ ] O número de colunas do UNION está certo? Testou com `NULL` em cada posição pra achar qual aceita string?
- [ ] Testou condição booleana simples (`1=1` vs `1=2`) antes de ir direto pra extração completa?
- [ ] Esse campo pode estar sendo reutilizado em outro fluxo (second-order)?
- [ ] Já tentou OAST (Burp Collaborator) se nada mais responde de forma observável?
- [ ] Conferiu o cheat sheet de sintaxe por banco antes de montar a query final?

---

*Fontes: PortSwigger Web Security Academy — [SQL injection](https://portswigger.net/web-security/sql-injection), [SQL injection cheat sheet](https://portswigger.net/web-security/sql-injection/cheat-sheet). Conteúdo reescrito e reorganizado para fins de estudo; não é cópia do material original.*
