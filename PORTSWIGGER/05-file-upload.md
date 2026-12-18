# BSCP Cheat Sheet — Revisão

> Material de reconhecimento para a prova do Burp Suite Certified Practitioner (BSCP).
> Baseado no conteúdo oficial do PortSwigger Web Security Academy.
> **Sem payloads prontos** — o objetivo é reconhecer o padrão e saber o fluxo de ataque; os payloads testados ficam nas suas próprias notas de lab.

---

## 📁 File Upload Vulnerabilities

### Sinais de identificação (o que te faz suspeitar)

- Qualquer função de **upload de imagem, avatar, documento ou anexo**, mesmo que pareça inofensiva — todo upload merece ser testado.
- Resposta do servidor indicando **onde o arquivo ficou acessível** (URL de retorno, campo de preview, link no perfil) — sem isso, você não consegue disparar a execução do arquivo depois.
- Validação que parece se basear **só no header `Content-Type` do multipart**, sem checar o conteúdo de fato — teste trocando esse header mantendo o conteúdo malicioso.
- Mensagens de erro que mencionam **extensão bloqueada** — indica blacklist, que é sempre incompleta por natureza.
- Upload que **verifica dimensões da imagem ou aceita qualquer arquivo "parecido" com imagem** — indica validação de conteúdo mais robusta, mas ainda testável via polyglot.
- **Funcionalidade de upload via URL** (ex: "importar avatar de um link") — abre a porta para race condition no download/validação, além de SSRF.
- Servidor que responde a requisições **`OPTIONS`** anunciando suporte a `PUT` — vetor de upload alternativo, às vezes esquecido pelos desenvolvedores.
- Diretórios diferentes dentro do mesmo domínio com **comportamento diferente de execução de script** (um permite, outro não) — indica configuração inconsistente entre proxy reverso/load balancer e os servidores reais por trás.

### Fluxo de decisão

1. **Descubra onde o arquivo enviado pode ser acessado depois.** Sem um caminho de requisição de volta, não há exploração — confirme isso antes de qualquer coisa (acesse a imagem enviada e veja a URL).
2. **Teste o caso mais simples primeiro**: suba um web shell com a extensão nativa do servidor (`.php`, `.jsp`, `.asp`, conforme a stack identificada) sem nenhuma ofuscação. Se passar, pronto — RCE direto.
3. **Se houver blacklist de extensão**, tente:
   - extensões alternativas e menos óbvias que ainda são executáveis (variações de extensão para a mesma linguagem de servidor);
   - manipular case (ex: variar maiúsculas/minúsculas na extensão, já que a validação pode ser case-sensitive e o mapeamento de MIME não);
   - múltiplas extensões (arquivo com duas extensões, pra ver qual delas o parser realmente usa);
   - caracteres finais que alguns parsers ignoram (ponto, espaço extra no fim do nome);
   - encoding de URL (simples ou duplo) em pontos e barras do nome do arquivo;
   - ponto e vírgula ou null byte (cru ou URL-encoded) antes da extensão real;
   - caracteres Unicode multibyte que podem normalizar para ponto ou null byte;
   - se a blacklist remove a string proibida só uma vez (não recursivamente), montar um nome onde, depois da remoção, ainda sobra uma extensão válida.
4. **Se houver whitelist** ou verificação de MIME: teste se o servidor confia cegamente no `Content-Type` da parte do multipart — nesse caso, basta trocar esse header mantendo o payload, sem precisar ofuscar nada no nome do arquivo.
5. **Se houver verificação de conteúdo de fato** (dimensões, assinatura/magic bytes): considere um **arquivo polyglot** — um arquivo que é válido como imagem (passa na checagem de assinatura/dimensão) mas também contém código que será interpretado em outro contexto.
6. **Teste upload para outro diretório** via manipulação do campo `filename` (indício de path traversal) — a ideia é escapar do diretório de upload (restrito) para um diretório onde o servidor de fato executa scripts.
7. **Se não conseguir RCE**, não desista — avalie:
   - upload de HTML/SVG para **XSS armazenado** (funciona só se o arquivo for servido a partir da mesma origem onde você fez upload, por causa do same-origin policy);
   - se o servidor processa formatos como `.doc`/`.xls`/XML internamente, teste **XXE** via o parser desses formatos.
8. **Se houver upload via URL** (a aplicação busca o arquivo remotamente): pense em race condition — o arquivo é baixado para um diretório temporário antes da validação, e se o nome desse diretório for previsível/pseudo-aleatório, pode ser possível acessá-lo durante a janela de validação. Enviar um arquivo grande (processado em chunks, payload no início + padding) aumenta essa janela.
9. **Sempre teste `PUT`** em endpoints relevantes, mesmo sem upload visível na UI — envie `OPTIONS` para ver se o método é suportado.

### Encadeamentos

- **Upload de arquivo em diretório vulnerável a path traversal** → RCE completo, mesmo com blacklist "robusta" na pasta de upload original.
- **Upload via URL** → conecta direto com SSRF (o servidor faz a requisição) e com race conditions.
- **Upload de SVG/HTML sem sanitização** → Stored XSS, que por sua vez pode encadear com roubo de sessão, CSRF ou pivotar para access control.
- **Upload de arquivo XML-based (.doc, .xls)** → XXE, que por sua vez pode levar a SSRF ou leitura de arquivo local — é o mesmo padrão de pensamento do estágio 3 da prova.
- **Content-Type confiado sem validação de conteúdo** → é um primo direto da lógica de "confiança excessiva em controle client-side" vista em Business Logic — o raciocínio de "o servidor confia em algo que eu controlo" se repete.

### Pegadinhas da Academy

- Servidores só executam um tipo de arquivo se estiverem **explicitamente configurados para isso**; se não estiverem, podem devolver erro ou **servir o conteúdo como texto puro** — o que, por si só, já pode vazar código-fonte sensível (information disclosure), mesmo sem conseguir RCE.
- Arquivos de configuração específicos de diretório (`.htaccess` no Apache, `web.config` no IIS) às vezes podem ser enviados pelo próprio atacante — se isso for possível, você pode **redefinir qual extensão é tratada como executável**, contornando até blacklists bem feitas.
- O mesmo domínio pode esconder **múltiplos servidores atrás de um proxy reverso/load balancer**, cada um com configuração diferente — um teste que falha em um ponto pode funcionar em outro caminho da mesma aplicação.
- Verificação de assinatura de arquivo (magic bytes, tipo `FF D8 FF` no início de um JPEG) é mais robusta que checar só `Content-Type`, mas **não é à prova de falhas** — ferramentas como ExifTool permitem embutir código malicioso nos metadados de um arquivo que ainda passa na checagem de assinatura (polyglot).
- Frameworks modernos já mitigam bem race conditions (upload para pasta temporária isolada, nome aleatorizado, validação antes de mover para o destino final) — mas **implementações próprias e caseiras** de upload (sem usar o framework) reintroduzem esse risco, especialmente em upload-via-URL.
- Upload via **`PUT`** é um vetor que não aparece na interface visual nenhuma — só existe se o servidor estiver configurado pra aceitar o método, por isso vale sempre testar com `OPTIONS`.

### Se travar

- [ ] Já confirmou onde o arquivo enviado fica acessível (a URL de retorno existe e você consegue requisitá-la)?
- [ ] Testou a extensão nativa sem ofuscação nenhuma primeiro?
- [ ] Testou todas as técnicas de ofuscação de extensão (case, múltipla extensão, caracteres finais, encoding simples/duplo, null byte/ponto-e-vírgula, Unicode multibyte, remoção não recursiva)?
- [ ] Testou trocar só o header `Content-Type` da parte do multipart, mantendo o conteúdo malicioso?
- [ ] Se há verificação de conteúdo/assinatura: já tentou um arquivo polyglot?
- [ ] Testou manipular o campo `filename` para path traversal, mirando outro diretório?
- [ ] Sem RCE: já tentou XSS via upload de HTML/SVG, servido na mesma origem?
- [ ] O servidor aceita formatos baseados em XML? Testou XXE através do parser desse formato?
- [ ] Testou `OPTIONS` nos endpoints relevantes pra ver se `PUT` está disponível?
- [ ] Se é upload por URL: já pensou em race condition no diretório temporário, e em aumentar a janela com um arquivo grande?

---

*Fonte: PortSwigger Web Security Academy — [File upload vulnerabilities](https://portswigger.net/web-security/file-upload). Conteúdo reescrito e reorganizado para fins de estudo; não é cópia do material original.*
