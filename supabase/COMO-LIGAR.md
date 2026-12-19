# Ligar o app de inventário ao Supabase (base compartilhada)

Sem o Supabase, o app roda em **modo demonstração**: cada celular guarda os próprios dados.
Com ele, a base SAP que o administrador importa aparece para todos, as contagens chegam
ao painel em tempo real e o acesso de cada pessoa depende da liberação de um administrador.

## 1. Criar o projeto (uma vez)
1. Entre em supabase.com e crie a sua conta (o plano gratuito basta).
2. Toque em **New project**: nome `inventario-auren`, região **South America (São Paulo)**,
   crie uma senha do banco e guarde-a.

## 2. Criar as tabelas
1. No projeto, abra **SQL Editor › New query**.
2. Cole todo o conteúdo de [`banco.sql`](banco.sql) e toque em **Run**. Deve aparecer "Success".

## 3. Endereço do app para o e-mail de confirmação
Em **Authentication › URL Configuration**, coloque em **Site URL** o endereço do app no GitHub Pages
(o mesmo link que você abre no celular). Assim o link do e-mail de confirmação abre o app.

## 4. Ligar o app
Em **Project Settings › API** (ou **Data API / API Keys**), copie:
- **Project URL** (termina em `.supabase.co`)
- a chave **anon public** (ou **publishable**). Essa chave é feita para ficar no app.
  Nunca use a chave **service_role** / **secret**.

Cole as duas em `index.html`, no bloco `window.APP_CONFIG` (`SUPABASE_URL` e `SUPABASE_ANON_KEY`),
ou mande para o Claude colocar.

## 5. Primeiro acesso e equipe
1. **Equipe pronta (opcional):** depois do `banco.sql`, rode no SQL Editor o bloco de pré-cadastro com os
   e-mails da equipe (o Claude prepara). Quem estiver nele entra liberado, com o perfil certo.
   Sem o bloco, a primeira pessoa que fizer o **Primeiro acesso** vira **administradora**.
2. Para incluir mais gente depois, use a aba **Usuários › Incluir novo contador** e pré-cadastre com nome, e-mail e perfil:
   Maiara Lima e João Pio como **Administrador**, Charles Silva como **Contador**.
3. Cada um faz o **Primeiro acesso** com o e-mail pré-cadastrado e já entra liberado.
   Quem se cadastrar sem estar na lista fica **Aguardando** até um administrador tocar em **Aprovar**.

Observação: o Supabase gratuito envia poucos e-mails de confirmação por hora. Se a confirmação demorar,
espere um pouco e tente de novo.
