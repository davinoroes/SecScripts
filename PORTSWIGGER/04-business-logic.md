# BSCP Cheat Sheet — Revisão

> Material de reconhecimento para a prova do Burp Suite Certified Practitioner (BSCP).
> Baseado no conteúdo oficial do PortSwigger Web Security Academy.
> **Sem payloads prontos** — o objetivo é reconhecer o padrão e saber o fluxo de ataque; os payloads testados ficam nas suas próprias notas de lab.

---

## 🧩 Business Logic Vulnerabilities

### O que é, em uma frase

São falhas de **design**, não de código malformado: a aplicação funciona "como programada", mas quem programou não previu que alguém usaria as regras de um jeito diferente do esperado. Por isso é o tópico mais difícil de automatizar e o que mais depende de raciocínio humano — exatamente o que a prova quer testar.

### Sinais de identificação (o que te faz suspeitar)

- **Qualquer fluxo com múltiplos passos** (carrinho → checkout → pagamento → confirmação; cadastro → verificação → login) — sempre existe a pergunta "o que acontece se eu pular ou repetir um passo?".
- **Validação que parece existir só no front-end** (JS desabilitando campo, dropdown com opções fixas, campo "readonly") — presença de controle client-side é convite para testar o mesmo campo direto no Burp.
- **Campos numéricos sem limite claro de validação** server-side: quantidade, valor de transferência, desconto, preço.
- **Qualquer cálculo de desconto, cupom, frete grátis ou preço dinâmico** — é a área clássica de lógica de negócio e a mais rica em bugs.
- Funcionalidade que **confia no usuário "para sempre" depois de uma verificação inicial** (ex: e-mail verificado uma vez, depois o campo de e-mail pode ser editado livremente sem reverificação).
- Parâmetros que, se **ausentes** (e não só com valor errado), mudam qual código é executado no servidor — comum em scripts que tratam múltiplas ações na mesma rota.
- Qualquer input que seja **criptografado pela aplicação e devolvido para você** (token, cookie assinado, parâmetro cifrado) — candidato a virar "oráculo de criptografia".
- **Parsing de e-mail** usado para checar domínio (`@empresa.com` = acesso especial) — zona clássica de discrepância de parser.

### Fluxo de decisão

1. **Mapeie o fluxo completo e todos os parâmetros** de cada etapa antes de atacar qualquer coisa — você precisa entender a regra de negócio pretendida antes de conseguir quebrá-la.
2. **Teste confiança excessiva no client-side**: pegue qualquer valor que o front-end controla (preço, desconto, role, step) e manipule direto via proxy, ignorando a interface.
3. **Teste inputs fora do esperado** (não convencionais): valores negativos, extremamente grandes, strings absurdamente longas, tipos de dado errados (string onde espera número), caracteres especiais. Pergunte-se: existe limite? O que acontece no limite? Há alguma normalização/transformação no input?
4. **Teste o fluxo fora de ordem**: pule etapas, repita uma etapa, volte para uma etapa anterior depois de avançar, acesse a etapa final diretamente via replay de uma request já vista no Burp (forced browsing).
5. **Teste remover parâmetros** (não só trocar o valor) um de cada vez — tanto o valor quanto o nome do parâmetro inteiro. Faça isso em query string, body e também em cookies. Preste atenção em mensagens de erro e stack traces que aparecem quando o estado fica inconsistente — costumam vazar informação valiosa.
6. **Pense no domínio do negócio**: o que um atacante ganharia aqui? Em loja, é desconto indevido. Em rede social, é inflar seguidores. Pergunte "o que essa funcionalidade existe para impedir, e como faço a aplicação acreditar que a condição foi satisfeita quando não foi?".
7. **Se há criptografia/assinatura envolvida com input seu**: veja se você pode usar a aplicação como "oráculo" — gerar ciphertext de dados arbitrários seus e reaproveitar esse ciphertext em outro campo que espera dado cifrado pelo mesmo mecanismo. Veja também se existe o oráculo reverso (um campo que decifra), o que facilita entender a estrutura esperada.
8. **Se há verificação de domínio de e-mail**: teste variações de encoding e estrutura do endereço para ver se duas partes da aplicação (ex: validação de cadastro vs. extração do domínio) interpretam o mesmo e-mail de formas diferentes.

### Encadeamentos

- **Pular etapa de 2FA/verificação** → é tecnicamente uma falha de lógica de sequência, mas aparece categorizada em Authentication — lembre que esse padrão de "forced browsing pulando passo" é o mesmo raciocínio nos dois tópicos.
- **Confiança excessiva no client-side** → mesmo padrão mental de access control (parâmetro de role/preço manipulável), só que aqui o foco é a regra de negócio (preço, desconto, estoque) e não a permissão em si.
- **Discrepância de parser de e-mail** → pode virar bypass de controle de acesso baseado em domínio (ex: acesso de admin para quem "parece" ter e-mail corporativo).
- **Encryption oracle** → se a aplicação usa o mesmo mecanismo de cifra em outro lugar (ex: cookie de sessão, token de reset), um oráculo de criptografia pode virar falsificação de sessão ou de token — conecta com os tópicos de Authentication e JWT.
- **Validação numérica fraca em transferência de valores** → pode levar a fraude financeira direta (valor negativo revertendo a direção da transação).

### Pegadinhas da Academy

- O exemplo clássico do PortSwigger: checar `if ($transferAmount <= $currentBalance)` sem bloquear **valores negativos** — isso inverte a direção da transferência e o atacante *recebe* dinheiro da vítima, porque qualquer número negativo "passa" na condição.
- Desconto por valor de pedido: adicionar itens até bater o limiar, aplicar o cupom, **depois remover os itens indesejados** — a aplicação só verificou a condição no momento da aplicação do cupom, não no fechamento do pedido.
- Remover um parâmetro inteiro (não só zerar o valor) costuma ter efeito diferente de só mandar valor vazio — sempre teste os dois casos separadamente.
- Erros e mensagens de debug que aparecem quando você força um estado inconsistente **são uma fonte valiosa de informação**, não só ruído — leia-as com atenção.
- "O usuário já foi verificado uma vez, então confio nele dali em diante" é a raiz de muitos bugs — sempre pergunte se a verificação é feita de novo em cada ação sensível ou só uma vez no passado.

### Se travar

- [ ] Mapeou TODOS os parâmetros de cada etapa do fluxo, incluindo os que parecem só de UI (readonly, dropdown, hidden)?
- [ ] Testou valores negativos, zero, extremamente altos e strings/tipos inesperados em cada campo numérico?
- [ ] Tentou pular etapa, repetir etapa e voltar para etapa anterior via replay no Burp?
- [ ] Removeu cada parâmetro individualmente (nome e valor) em vez de só trocar o valor?
- [ ] Testou isso também em cookies, não só em query string e body?
- [ ] Esse campo cifra algo que você controla? Dá pra usar como oráculo em outro campo da aplicação?
- [ ] Há verificação de domínio de e-mail em algum lugar? Testou discrepância de parsing?
- [ ] Pensou no objetivo de negócio real — o que um atacante ganharia explorando essa regra específica?

---

*Fontes: PortSwigger Web Security Academy — [Business logic vulnerabilities](https://portswigger.net/web-security/logic-flaws), [Examples of business logic vulnerabilities](https://portswigger.net/web-security/logic-flaws/examples). Conteúdo reescrito e reorganizado para fins de estudo; não é cópia do material original.*
