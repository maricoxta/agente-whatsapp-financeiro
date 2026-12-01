# Agente Financeiro: WhatsApp → Planilha

Mando uma despesa no WhatsApp (`mercado - crédito - R$48,03`) e ela vira uma linha na aba
**"3 - Despesas"** da minha planilha de controle financeiro, sem abrir o Excel.

> **Por que é interessante:** é uma ingestão orientada a eventos (webhook) que escreve num destino
> "hostil", uma planilha cheia de fórmulas e validações. A decisão central foi **não reescrever o
> arquivo**, e sim gravar pela automação COM do próprio Excel, para não corromper nada.

| | |
|---|---|
| **Entrada** | Webhook da Meta Cloud API (WhatsApp) |
| **Processamento** | Node/Express + parser com testes (`npm test`) |
| **Destino** | Excel via COM (`pywin32`), na instância já aberta ou numa invisível |
| **Custo** | R$ 0 (número de teste da Meta + ngrok gratuito com domínio estático) |

O que vai para cada coluna:
- **Descrição** ← primeira palavra ou frase da mensagem
- **Valor Previsto** ← valor informado
- **Data Vencimento** ← data em que a mensagem foi enviada

Formatos de mensagem aceitos:
```
mercado - crédito - R$48,03
mercado crédito 48,03 reais
mercado crédito 48,03
```
A palavra do meio (crédito, débito, pix, dinheiro, boleto...) é reconhecida e
descartada — hoje ela não é gravada em nenhuma coluna, pois a "Classificação"
da planilha usa outra lista (Custo de Vida / Dívida / Liberdade / Movimento
Interno).

## Como funciona (arquitetura)

```
WhatsApp (seu número) → Meta Cloud API → webhook (Node/Express, local)
                                              │
                                   parser.js (extrai descrição + valor)
                                              │
                                   python/append_expense.py
                                              │
                                   Excel via COM (grava a linha real)
```

A gravação usa automação real do Excel (COM), não uma biblioteca que reescreve
o arquivo inteiro — isso evita qualquer risco de corromper fórmulas, validações
ou elementos da planilha. Se a planilha já estiver aberta no seu Excel, o
script se conecta a essa mesma instância; caso contrário, abre uma instância
invisível, salva e fecha.

## Pré-requisitos

- Windows com Microsoft Excel
- Node.js
- Python com `pywin32`
- Uma conta em [developers.facebook.com](https://developers.facebook.com)
- [ngrok](https://ngrok.com/download) (ou similar) para expor o servidor local
  na internet, já que a Meta precisa alcançar seu webhook via HTTPS

## 1. Criar o app no Meta for Developers

1. Acesse https://developers.facebook.com/apps e crie um app do tipo
   **Business**.
2. Dentro do app, adicione o produto **WhatsApp**.
3. Na página **WhatsApp > Introdução (API Setup)** você verá:
   - Um **número de teste** gratuito já configurado
   - O **Temporary access token** (válido por 24h) ou gere um token
     permanente em *Business Settings > System Users*
   - O **Phone number ID**
4. Na mesma página, em "To", adicione **seu próprio número de WhatsApp** como
   destinatário de teste (a Meta envia um código de verificação por WhatsApp).

## 2. Configurar o projeto

```powershell
cd caminho\para\agente-whatsapp-financeiro
copy .env.example .env
```

Edite `.env` e preencha:
- `WHATSAPP_TOKEN` — o token da etapa anterior
- `WHATSAPP_PHONE_NUMBER_ID` — o Phone Number ID
- `VERIFY_TOKEN` — invente uma senha qualquer (vai repetir no painel da Meta)
- `ALLOWED_SENDER` — seu número em formato internacional, ex: `5511999999999`
  (recomendado, para que só suas mensagens sejam processadas)
- `PLANILHA_PATH` — caminho completo da sua planilha
- `NGROK_DOMAIN` — seu domínio estático do ngrok (etapa 4)

## 3. Rodar o servidor local

```powershell
cd caminho\para\agente-whatsapp-financeiro
npm install
npm start
```
Deve aparecer: `Agente financeiro escutando na porta 3000`.

## 4. Expor o servidor com ngrok (domínio fixo)

O plano grátis do ngrok muda a URL a cada reinício, a menos que você reserve
um **domínio estático** (grátis, 1 por conta):

1. Crie uma conta em https://dashboard.ngrok.com/signup
2. Pegue seu authtoken em https://dashboard.ngrok.com/get-started/your-authtoken
   e rode uma vez: `ngrok config add-authtoken SEU_TOKEN`
3. Reserve um domínio fixo em https://dashboard.ngrok.com/domains (algo como
   `seu-nome.ngrok-free.dev`)
4. Suba o túnel sempre com esse domínio:
   ```powershell
   ngrok http --url=seu-nome.ngrok-free.dev 3000
   ```

Coloque esse domínio em `NGROK_DOMAIN` no `.env`: o `start-agent.ps1` lê de lá.

## 5. Configurar o webhook na Meta

1. Em **Casos de uso > Conectar no WhatsApp > Etapa 2. Configuração da
   produção**, clique em **Editar** no Webhook.
2. **Callback URL**: `https://seu-nome.ngrok-free.dev/webhook`
3. **Verify Token**: o mesmo valor que você colocou em `VERIFY_TOKEN` no `.env`
4. Clique em **Verificar e salvar** (a Meta chama o `GET /webhook` do servidor
   para confirmar).
5. Na lista de **Campos do webhook**, ative o toggle do campo **`messages`**.

Como o domínio é fixo, essa configuração só precisa ser feita **uma vez** —
reiniciar o servidor, o túnel ou o PC não muda a URL.

## 6. Testar

Envie uma mensagem do seu WhatsApp para o número de teste da Meta, por
exemplo:
```
mercado - crédito - R$48,03
```
O agente deve responder confirmando o registro, e a linha aparecerá na aba
"3 - Despesas" da planilha (se estiver com o Excel aberto, o valor aparece
assim que a próxima ação de tela atualizar a planilha — o Excel salva
automaticamente).

## Inicialização automática (start-agent.ps1)

O arquivo `start-agent.ps1` sobe o servidor Node e o túnel ngrok juntos, e
**reinicia sozinho** qualquer um dos dois se ele cair (verifica a cada 15s).
Ele roda automaticamente porque há um atalho para ele na pasta de
inicialização do Windows:
`%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\AgenteFinanceiroWhatsApp.lnk`

Ou seja: **basta manter o PC ligado e logado** — o agente sobe sozinho no
login e se recupera de travamentos automaticamente. Os logs ficam em
`logs/` (`server.log`, `ngrok.log` e as versões `-err.log`).

Para rodar manualmente (sem esperar o login):
```powershell
powershell -ExecutionPolicy Bypass -File .\start-agent.ps1
```

Para remover a inicialização automática, apague o atalho `.lnk` mencionado
acima.

## Observações importantes

- **Mantenha o PC ligado e logado** — é assim que o agente "escuta" o
  WhatsApp continuamente (a gravação depende do Excel local).
- **Token permanente**: o `WHATSAPP_TOKEN` atual é de um System User
  (`expires_at: 0`), não expira sozinho — mas se for revogado no Business
  Settings, precisa gerar outro.
- **Não versionar o `.env`** (já está no `.gitignore`) — ele contém tokens
  sensíveis.
- Se a planilha estiver aberta no Excel no momento em que uma mensagem chega,
  o script escreve diretamente nessa instância aberta; se não estiver aberta,
  ele abre, grava e fecha sozinho.
- Mensagens que não seguem nenhum dos 3 formatos reconhecidos recebem uma
  resposta de erro pelo WhatsApp e não são gravadas.
- A confirmação de recebimento por WhatsApp só funciona depois que a conta
  completar a **verificação de empresa** na Meta (sem ela, a Meta bloqueia
  envios para números no Brasil com o erro 130497). A gravação na planilha
  não depende disso.

## Rodar os testes automatizados do parser

```powershell
npm test
```

## Limitações e próximos passos

- **Depende do PC ligado**, porque a gravação usa o Excel local. O próximo passo natural é trocar
  o destino por uma planilha na nuvem (Google Sheets API ou Microsoft Graph) e o servidor por uma
  função serverless, eliminando o ngrok.
- [ ] Validar a assinatura `X-Hub-Signature-256` da Meta no webhook. Hoje o filtro é só
  `ALLOWED_SENDER`, e quem souber a URL pode forjar o remetente.
- [ ] Gravar a forma de pagamento (crédito, débito, pix…), que hoje é reconhecida e descartada.
