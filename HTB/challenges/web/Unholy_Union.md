k# Challenge - Unholy Union

**Categoria:** Web  
**Dificuldade:** Very Easy  
**Vulnerabilidade:** SQL Injection

## 1. Análise do código-fonte

Neste challenge temos acesso ao código-fonte da aplicação. Durante a análise, foi identificada uma vulnerabilidade de SQL Injection no trecho responsável por realizar consultas ao inventário:

```javascript
sqlQuery = `SELECT * FROM inventory WHERE name LIKE '%${query}%'`;
```

O problema está na ausência de parametrização da query. O valor recebido pela variável `query` é concatenado diretamente à instrução SQL, permitindo que um usuário manipule sua estrutura.

Ao enviar uma aspas simples (`'`), a aplicação retorna um erro de sintaxe do MariaDB, confirmando que a entrada está interferindo na consulta.

## 2. Exploração

Para automatizar a exploração, utilizei o SQLMap, que conseguiu identificar a vulnerabilidade e permitiu consultar diretamente o banco de dados.

Como o objetivo era obter a flag, executei:

```bash
sqlmap -r request.txt --batch -D halloween_inventory -T flag -C flag --dump
```

O comando realiza o dump da coluna `flag`, pertencente à tabela `flag`, no banco de dados `halloween_inventory`.

Com isso, foi possível recuperar diretamente a flag do desafio.

## 3. Flag

```text
HTB{un10n_1Nj3ct1on_15_345y_t0_l34rn_r1gh17?}
```
