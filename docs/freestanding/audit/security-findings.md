# Riscos em aberto

A seleção textual de IR pode quebrar com mudanças do compilador. O teste
confere que uma chamada hospedada é recusada. A imagem usa segmentos RX
e RW separados. O carregador ainda deverá configurar as páginas e NX.
Não há IDT, proteção de pilha ou validação de scripts externos.
