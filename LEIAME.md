# Calendário da Campanha (D&D)

Arquivos: `index.html` (HTML + CSS + JS, tudo em um só) e `supabase.sql`. Sem build, sem frameworks.

## Como a segurança funciona (sem cadastro)

O nome **não** é uma senha. Por isso:

- Na primeira entrada, o servidor cria o participante e gera um **código de edição** aleatório (ex.: `A1B2-C3D4-E5F6`). Ele aparece uma vez; a pessoa deve guardá-lo.
- O navegador guarda o código (localStorage), então no mesmo aparelho a pessoa volta sem digitar nada.
- Em outro aparelho: nome + código.
- Se o nome já existe e a pessoa não tem o código, o site pede outro nome.
- O banco guarda só o **hash** do código, em tabela que o navegador não consegue ler.
- As tabelas têm RLS: o público só **lê**. Toda escrita passa por funções (`set_availability` etc.) que conferem o código. Ninguém altera as marcações de outra pessoa só digitando o nome.
- A chave usada no site é a pública (anon/publishable). A `service_role` nunca vai no frontend.

Limitações: quem tem o link vê os nomes e marcações, e qualquer pessoa com o link pode criar um nome novo (há um limite de 40 participantes). Quem perder o código perde a edição daquele nome; você pode apagar a linha em Table Editor > `participants` para liberar o nome.

## 1. Configurar o Supabase

1. Crie uma conta e um projeto gratuito em supabase.com.
2. Abra **SQL Editor > New query**, cole o conteúdo de `supabase.sql` e clique em **Run**.
3. Em **Project Settings > API**, copie a **Project URL** e a chave pública (**anon** ou **publishable**).
4. No `index.html`, preencha `SUPABASE_URL` e `SUPABASE_ANON_KEY` no topo do script.

Obs.: projetos gratuitos do Supabase são pausados após cerca de 7 dias sem uso. Se acontecer, é só clicar em "Restore" no painel.

## 2. Testar no seu computador

Abra o `index.html` direto no navegador (ou rode `npx serve` na pasta). O status no canto superior deve mostrar "● Ao vivo".

Roteiro de teste (principalmente marcar e desmarcar):

1. Entre com um nome e salve o código mostrado.
2. Com "Disponível" selecionado, toque no dia 5: ele fica verde na hora. **Atualize a página (F5):** continua marcado.
3. Toque no dia 5 de novo: a marcação some. **Atualize:** continua sem marcação.
4. Escolha "Talvez" e toque no dia 7 (vira amarelo); toque de novo: remove. Marque o dia 7 como "Indisponível" e confira o vermelho.
5. Abra uma **janela anônima** (ou o celular), entre com outro nome e marque o dia 5. Na primeira janela, o dia 5 passa a mostrar o contador sem recarregar (em segundos).
6. Na janela anônima, tente entrar com o primeiro nome: deve pedir o código. Com o código correto, as marcações do passo 2 aparecem; com código errado, é recusado.
7. Toque num dia e confira a lista por categoria; confira "Melhores dias" (só conta "Disponível"; empates aparecem juntos).

## 3. Publicar e compartilhar

Qualquer hospedagem de site estático gratuita serve:

- **Netlify Drop:** acesse app.netlify.com/drop e arraste a pasta. Você recebe um link.
- **GitHub Pages:** envie a pasta para um repositório e ative Pages em Settings.
- **Cloudflare Pages / Vercel:** também funcionam com a pasta estática.

Mande o link no grupo. Cada pessoa entra com o próprio nome. Se mudar a chave ou o projeto, edite o `index.html` e publique de novo.

## Detalhes técnicos

- Clicar num dia aplica o estado escolhido em "Marcar como"; clicar de novo no **mesmo** estado remove a linha do banco. Com outro estado selecionado, o dia passa para esse estado.
- As gravações entram numa fila (mantêm a ordem dos cliques) e a tela só aceita dados do servidor quando não há gravação pendente. Isso evita que uma atualização atrasada desfaça o seu clique.
- Realtime + atualização a cada 30 s + atualização ao voltar para a aba.
- O Supabase retorna até 1000 linhas por consulta; com até 30 pessoas isso cobre os 31 dias.
