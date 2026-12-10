# BSCP Cheat Sheet — Revisão

> Material de reconhecimento para a prova do Burp Suite Certified Practitioner (BSCP).
> Baseado no conteúdo oficial do PortSwigger Web Security Academy.
> **Sem payloads prontos** — o objetivo é reconhecer o padrão e saber o fluxo de ataque; os payloads testados ficam nas suas próprias notas de lab.

---

## 🔑 Authentication

### Sinais de identificação (o que te faz suspeitar)

- Login retorna **mensagens de erro diferentes** para "usuário inválido" vs "senha inválida" (mesmo que a diferença seja 1 caractere invisível no HTML).
- **Status code ou tempo de resposta variando** entre tentativas de login — indício de short-circuit lógico (só checa senha se o usuário existir).
- Fluxo de login em **múltiplas etapas** (usuário → senha → 2FA), especialmente se cada etapa é uma página/endpoint separado.
- Cookie de sessão ou de "remember me" que parece **codificado de forma previsível** (Base64 simples, concatenação de username+timestamp).
- Funcionalidade de **reset de senha via URL** com token — verifique se o token é validado de novo no momento do submit, e não só na hora de abrir a página.
- Mudança de senha que **aceita o username como campo oculto/parâmetro** em vez de pegar da sessão.
- Endpoints de **HTTP Basic Auth** (header `Authorization: Basic`) sem rate limiting aparente.
- **Bloqueio de conta ou de IP** que parece resetar o contador quando você faz login com sucesso (ou após um tempo fixo).

### Fluxo de decisão

1. **Mapeie o fluxo completo de login**, inclusive "esqueci minha senha", "mudar senha" e 2FA, se existir. Cada etapa é uma superfície separada.
2. No login simples: teste enumeração de username primeiro (status code, mensagem, tempo de resposta). Se der certo, parta para brute-force de senha combinando a lista de usuários válidos.
3. Se houver **bloqueio de conta**: teste se o bloqueio é por tentativa (password-spraying com poucas senhas candidatas em muitos usuários) ou por IP (teste reset do contador ao logar com sucesso).
4. Se houver **2FA em duas etapas**: tente pular direto para a página pós-login sem completar a segunda etapa. Se não der, veja se o cookie/estado da primeira etapa identifica o usuário de forma manipulável (ex: cookie com o username em texto claro) — aí você pode tentar logar como você mesmo e trocar o identificador para atacar outro usuário no passo 2.
5. Se houver **"remember me"**: crie sua própria conta, se possível, e compare seu cookie com tentativas de alterar username/senha para deduzir o padrão de geração.
6. No **reset de senha**: veja se o parâmetro de identificação do usuário é previsível (`?user=`) ou um token de alta entropia. Se for token, teste se ele é revalidado no submit final, e preste atenção em como a URL do reset é gerada (isso conecta direto com host header attacks → password reset poisoning).

### Encadeamentos (onde isso aparece junto com outras coisas)

- **Password reset poisoning** → depende de Host Header attacks (o reset é gerado com base no header `Host`).
- **Reset/mudança de senha com username em campo oculto** → pode virar enumeração de usuários e depois brute-force.
- **Cookie "remember me" mal construído** → se roubado via XSS, permite deduzir a lógica de geração e falsificar sessão de outro usuário.
- **2FA bypassado via cookie manipulável** → geralmente seguido de brute-force do código de verificação (4-6 dígitos, sem rate limit).

### Pegadinhas da Academy

- A diferença entre mensagens de erro às vezes é **um único caractere**, não visível na renderização — sempre compare o response bruto, não só o que aparece na tela.
- Em fluxos multi-etapa, **"logado" não significa "autenticado completamente"** — o servidor pode já ter te dado acesso a páginas internas antes do 2FA.
- Rate limiting por IP pode ser contornável manipulando headers de IP (tema mais aprofundado em host header/IP spoofing).
- **Captcha e bloqueio automático** após N tentativas erradas de 2FA são inúteis se você conseguir automatizar com macros do Burp Intruder/Turbo Intruder.

### Se travar

- [ ] Releu a mensagem de erro em modo raw (não renderizado)?
- [ ] Testou todos os métodos HTTP no endpoint de login/reset (não só POST)?
- [ ] Olhou o `Set-Cookie` de cada etapa do fluxo — tem algo identificando a conta de forma manipulável?
- [ ] O token de reset aparece em algum outro lugar (resposta de outro endpoint, e-mail simulado, parâmetro de outra request)?

---

## 🔒 Access Control (incluindo IDOR)

### Sinais de identificação

- URLs ou endpoints de **funcionalidade administrativa que "parecem" protegidos só porque não têm link visível** na interface (security by obscurity).
- Parâmetros como `role`, `admin`, `isAdmin`, campos ocultos de formulário, ou valores em cookie que **parecem controlar permissão**.
- Resposta de API ou HTML com **JavaScript condicional baseado em role** (`if (isAdmin) {...}`) que revela URLs sensíveis mesmo para quem não é admin.
- Controle de acesso implementado **no front-end/gateway por URL + método HTTP** — teste trocar o método (GET↔POST↔PUT) na mesma URL.
- Qualquer parâmetro do tipo `?id=123` que identifique um recurso pertencente a um usuário → candidato a IDOR.
- **Processos de múltiplos passos** (preencher → revisar → confirmar) onde só o primeiro passo parece ter controle de acesso.
- Controle de acesso baseado no header **`Referer`**.
- Discrepância de **capitalização ou barra final** na URL (`/ADMIN` vs `/admin`, `/admin/deleteUser` vs `/admin/deleteUser/`).
- Headers não-padrão aceitos pelo framework, como `X-Original-URL` ou `X-Rewrite-URL`, que podem sobrescrever a URL usada na decisão de acesso.

### Fluxo de decisão

1. **Enumere toda a superfície autenticada** com um usuário de baixo privilégio: todo endpoint, parâmetro e verbo HTTP.
2. Teste **acesso direto a funcionalidade vertical** (ex: `/admin`) sem estar logado como admin, inclusive via `robots.txt`, comentários no HTML/JS, e wordlists de brute-force de diretório.
3. Em qualquer parâmetro que pareça controlar role/permissão (hidden field, cookie, query string): **tente valores diferentes** (`admin=true`, `role=1/2`).
4. Se a camada de controle parece estar **no proxy/gateway e não na aplicação**: teste variação de método HTTP e os headers `X-Original-URL`/`X-Rewrite-URL`.
5. Teste **variações de path** (maiúsculas, barra final, extensão de arquivo falsa tipo `.anything` se for Spring) para ver se contornam o matching do controle de acesso.
6. Para **IDOR horizontal**: pegue o parâmetro que identifica seu próprio recurso e troque por valores de outro usuário — incrementais primeiro, GUID depois (olhe se o GUID vaza em outro lugar da aplicação, tipo comentários/mensagens).
7. Se achar IDOR horizontal, **sempre teste se o alvo pode ser um admin** → isso vira horizontal-to-vertical.
8. Em **processos de múltiplos passos**: tente pular direto para o último passo, enviando os parâmetros necessários sem passar pelos passos anteriores.
9. Teste controle via `Referer`: forje o header diretamente em vez de navegar pela UI.

### Encadeamentos

- **IDOR horizontal → vertical**: acessar conta de outro usuário que por acaso é admin (ou resetar a senha dele).
- **Parâmetro de role manipulável** encontrado em JSON de registro/perfil → geralmente serve de gancho pra JWT attacks (claims de role dentro do token) e para mass assignment em API testing.
- **Discrepância de URL-matching** é a mesma lógica usada em alguns bypass de WAF/cache poisoning — vale lembrar esse padrão de pensamento.
- **Vazamento de GUID** de outro usuário costuma vir de **information disclosure** (mensagens, reviews, respostas de API verbosas).

### Pegadinhas da Academy

- Esconder a URL não é controle de acesso — ela pode vazar via `robots.txt`, JS condicional, ou até comentários HTML.
- Um redirect para login **não impede vazamento de dados**: se a resposta do redirect ainda contém dados sensíveis no corpo, o ataque funciona mesmo que o servidor "tenha percebido" que você não deveria acessar aquilo.
- Controles aplicados **só na camada de gateway/proxy** (e não na aplicação) são o alvo perfeito para bypass via método HTTP ou headers de override.
- **Localização geográfica** como controle de acesso é contornável via proxy/VPN — não é incomum aparecer disfarçado de "feature restrita por região".

### Se travar

- [ ] Testou todos os verbos HTTP (GET, POST, PUT, DELETE, PATCH) no mesmo endpoint?
- [ ] Testou `X-Original-URL` e `X-Rewrite-URL`?
- [ ] Comparou a resposta de um recurso negado — ela realmente não vaza nada no corpo antes do redirect?
- [ ] Tem algum parâmetro (hidden field, JSON body, cookie) carregando role/id que você ainda não tentou manipular?
- [ ] O fluxo tem mais de um passo? Você tentou pular direto pro passo final?
- [ ] Testou variações de case e barra final na URL?

---

*Fontes: PortSwigger Web Security Academy — [Authentication](https://portswigger.net/web-security/authentication), [Access control](https://portswigger.net/web-security/access-control). Conteúdo reescrito e reorganizado para fins de estudo; não é cópia do material original.*
