const formulario = document.getElementById("painel");
const lista = document.getElementById("lista");
const textoVazio = document.getElementById("vazio");
const totalEl = document.getElementById("total");
const botaoComprar = document.getElementById("btn-comprar");

const precoBase = parseFloat(formulario.dataset.preco);  
const maximo = parseInt(formulario.dataset.maximo);      

function formatarReais(valor) {
  return "R$ " + valor.toFixed(2).replace(".", ",");
}

// Recalcula total, texto de "vazio" e estado do botao
function atualizar() {
  const selects = lista.querySelectorAll("select");
  let total = 0;
  selects.forEach(function (select) {
    total += select.value === "meia" ? precoBase / 2 : precoBase;
  });

  totalEl.textContent = formatarReais(total);
  botaoComprar.disabled = selects.length === 0;
  textoVazio.style.display = selects.length === 0 ? "block" : "none";
}

// Cria a linha do painel para uma cadeira
function adicionarLinha(id, nome) {
  const linha = document.createElement("div");
  linha.className = "linha-ingresso";
  linha.id = "linha-" + id;
  linha.innerHTML =
    "<span>Cadeira <strong>" + nome + "</strong></span>" +
    '<input type="hidden" name="assento" value="' + id + '">' +
    '<select name="tipo">' +
    '<option value="inteira">Inteira</option>' +
    '<option value="meia">Meia (50%)</option>' +
    "</select>";

  linha.querySelector("select").addEventListener("change", atualizar);
  lista.appendChild(linha);
}

// Clique em cada cadeira livre
document.querySelectorAll(".mapa .assento.livre").forEach(function (cadeira) {
  cadeira.addEventListener("click", function () {
    const id = cadeira.dataset.id;
    const jaSelecionada = cadeira.classList.contains("selecionado");

    if (!jaSelecionada && lista.children.length >= maximo) {
      alert("Máximo de " + maximo + " ingressos por compra.");
      return;
    }

    cadeira.classList.toggle("selecionado");

    if (jaSelecionada) {
      document.getElementById("linha-" + id).remove();   // desmarcou
    } else {
      adicionarLinha(id, cadeira.dataset.nome);          // marcou
    }
    atualizar();
  });
});

atualizar();
