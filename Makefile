CXX = g++
CXXFLAGS = -std=c++17 -O2 -Wall -Wextra -pedantic
CPPFLAGS = -Isrc -MMD -MP
OPENCV_PKG := $(shell pkg-config --exists opencv5 && echo opencv5 || echo opencv4)
OPENCV_CFLAGS := $(patsubst -I%,-isystem %,$(shell pkg-config --cflags $(OPENCV_PKG)))
OPENCV_LIBS = -lopencv_core -lopencv_imgproc -lopencv_imgcodecs

SRC_DIR = src
OBJ_DIR = build/obj
BIN_DIR = build/bin
DATA_ORIGINAL = data/original
DATA_PREPROCESADO = data/preprocesado
SEMILLA ?= 42

PROGRAMAS_SRC := $(wildcard $(SRC_DIR)/*.cpp)
COMUNES_SRC := $(wildcard $(SRC_DIR)/*/*.cpp $(SRC_DIR)/*/*/*.cpp)

PROGRAMAS := $(patsubst $(SRC_DIR)/%.cpp,$(BIN_DIR)/%,$(PROGRAMAS_SRC))
PROGRAMAS_OBJ := $(patsubst $(SRC_DIR)/%.cpp,$(OBJ_DIR)/%.o,$(PROGRAMAS_SRC))
COMUNES_OBJ := $(patsubst $(SRC_DIR)/%.cpp,$(OBJ_DIR)/%.o,$(COMUNES_SRC))
DEPS := $(patsubst $(SRC_DIR)/%.cpp,$(OBJ_DIR)/%.d,$(PROGRAMAS_SRC) $(COMUNES_SRC))

TEX_DIR = tex
TEX_ENTREGAS = 0-estado-del-arte 1-avance 2-implementacion 3-final
TEX_PDFS := $(foreach e,$(TEX_ENTREGAS),$(TEX_DIR)/$(e)/main.pdf)
PDFLATEX = pdflatex -shell-escape -interaction=nonstopmode -halt-on-error
BIBTEX = bibtex
TEX_AUX = aux log bbl blg out toc nav snm vrb lof lot fls fdb_latexmk synctex.gz

# Entrega: <apellido><inicial><rol sin DV>, con el informe y el codigo en carpetas aparte.
ENTREGA = PeñalozaM202373037
ENTREGA_DIR = build/$(ENTREGA)
INFORME_DIR = $(TEX_DIR)/2-implementacion
# Presentacion final: solo las diapositivas, en build/final/ para no pisar el zip de la entrega 2.
PRESENTACION_DIR = $(TEX_DIR)/3-final
FINAL_DIR = build/final
CODIGO = Makefile README.md .clang-format src scripts

PREPROCESADO_STAMP := $(DATA_PREPROCESADO)/.generado
IMAGENES_ORIGINALES := $(wildcard $(DATA_ORIGINAL)/*.jpg $(DATA_ORIGINAL)/*.jpeg)

.PHONY: all programas preprocesado run run-exhaustiva run-compare experimentos figuras entrega entrega-only entrega-final clean clean-datos distclean help \
	pdf pdf-estado-del-arte pdf-avance pdf-implementacion pdf-final clean-tex distclean-tex
.SECONDEXPANSION:
.SECONDARY: $(PROGRAMAS_OBJ)

all: programas preprocesado

programas: $(PROGRAMAS)

$(BIN_DIR)/%: $(OBJ_DIR)/%.o $(COMUNES_OBJ)
	@mkdir -p $(@D)
	$(CXX) $(CXXFLAGS) $^ -o $@ $(OPENCV_LIBS)

$(OBJ_DIR)/%.o: $(SRC_DIR)/%.cpp
	@mkdir -p $(@D)
	$(CXX) $(CPPFLAGS) $(CXXFLAGS) $(OPENCV_CFLAGS) -c $< -o $@

preprocesado: $(PREPROCESADO_STAMP)

$(PREPROCESADO_STAMP): $(SRC_DIR)/preprocesar.cpp $(IMAGENES_ORIGINALES) | $(BIN_DIR)/preprocesar
	$(RM) -r $(DATA_PREPROCESADO)/imagenes $(DATA_PREPROCESADO)/instancias
	./$(BIN_DIR)/preprocesar $(DATA_ORIGINAL) $(DATA_PREPROCESADO) $(SEMILLA)
	@touch $@

run: $(BIN_DIR)/main preprocesado
	@./$(BIN_DIR)/main

run-exhaustiva: $(BIN_DIR)/exhaustiva preprocesado
	@./$(BIN_DIR)/exhaustiva

run-compare: $(BIN_DIR)/compare
	@./$(BIN_DIR)/compare

experimentos: $(BIN_DIR)/main $(BIN_DIR)/exhaustiva $(BIN_DIR)/compare preprocesado
	@bash scripts/experimentos.sh

figuras: $(BIN_DIR)/main $(BIN_DIR)/exhaustiva $(BIN_DIR)/segmentar preprocesado
	@bash scripts/figuras.sh

# Pipeline completo (instancias, experimentos, figuras e informe) y zip de la entrega.
entrega:
	@$(MAKE) --no-print-directory all experimentos figuras
	@$(MAKE) --no-print-directory entrega-only

# Solo informe y zip: no compila ni ejecuta algoritmos; usa los CSV y figuras ya generados.
entrega-only:
	$(RM) $(INFORME_DIR)/main.pdf
	@$(MAKE) --no-print-directory pdf-implementacion clean-tex
	$(RM) -r $(ENTREGA_DIR) $(ENTREGA).zip
	mkdir -p $(ENTREGA_DIR)/informe $(ENTREGA_DIR)/codigo/data
	cp -r $(INFORME_DIR)/. $(ENTREGA_DIR)/informe/
	cp -r $(CODIGO) $(ENTREGA_DIR)/codigo/
	cp -r $(DATA_ORIGINAL) $(ENTREGA_DIR)/codigo/data/
	cd build && zip -qr ../$(ENTREGA).zip $(ENTREGA)
	$(RM) -r $(ENTREGA_DIR)
	@echo "[i] $(ENTREGA).zip listo"

# Presentacion final: recompila las diapositivas y las empaqueta; no ejecuta algoritmos.
entrega-final:
	$(RM) $(PRESENTACION_DIR)/main.pdf
	@$(MAKE) --no-print-directory pdf-final clean-tex
	$(RM) -r $(FINAL_DIR)
	mkdir -p $(FINAL_DIR)/$(ENTREGA)
	cp $(PRESENTACION_DIR)/main.pdf $(FINAL_DIR)/$(ENTREGA)/presentacion.pdf
	cd $(FINAL_DIR) && zip -qr $(ENTREGA).zip $(ENTREGA)
	$(RM) -r $(FINAL_DIR)/$(ENTREGA)
	@echo "[i] $(FINAL_DIR)/$(ENTREGA).zip listo"

# Informes y presentaciones (pdflatex + bibtex), una carpeta por entrega.
pdf: $(TEX_PDFS)
pdf-estado-del-arte: $(TEX_DIR)/0-estado-del-arte/main.pdf
pdf-avance: $(TEX_DIR)/1-avance/main.pdf
pdf-implementacion: $(TEX_DIR)/2-implementacion/main.pdf
pdf-final: $(TEX_DIR)/3-final/main.pdf

$(TEX_DIR)/%/main.pdf: $$(wildcard $(TEX_DIR)/$$*/*.tex $(TEX_DIR)/$$*/*.bib)
	cd $(@D) && $(PDFLATEX) main.tex && $(BIBTEX) main && $(PDFLATEX) main.tex && $(PDFLATEX) main.tex

clean:
	$(RM) -r $(OBJ_DIR) $(BIN_DIR)

clean-datos:
	$(RM) -r $(DATA_PREPROCESADO)/imagenes $(DATA_PREPROCESADO)/instancias $(PREPROCESADO_STAMP)

clean-tex:
	@for e in $(TEX_ENTREGAS); do for x in $(TEX_AUX); do $(RM) $(TEX_DIR)/$$e/*.$$x; done; $(RM) -r $(TEX_DIR)/$$e/_minted* $(TEX_DIR)/$$e/_minted; done

distclean-tex: clean-tex
	$(RM) $(TEX_PDFS)

distclean: clean clean-datos

help:
	@echo "make                Compila y genera las instancias"
	@echo "make programas      Solo compila"
	@echo "make preprocesado   Solo genera las instancias"
	@echo "make run            Compila y ejecuta main"
	@echo "make run-exhaustiva Calcula el optimo exacto (programacion dinamica)"
	@echo "make run-compare    Compara greedy y tabu contra el optimo exacto"
	@echo "make experimentos   Grilla de T e iteraciones sobre las 30 instancias (CSV)"
	@echo "make figuras        Imagenes segmentadas para el informe"
	@echo "make entrega        Pipeline completo + zip con informe/ y codigo/"
	@echo "make entrega-only   Solo informe + zip, sin ejecutar algoritmos"
	@echo "make entrega-final  Zip con las diapositivas de la presentacion final (build/final/)"
	@echo "make clean          Elimina lo compilado"
	@echo "make clean-datos    Elimina las instancias generadas"
	@echo "make distclean      clean + clean-datos"
	@echo "make pdf            Compila todos los informes y presentaciones (tex/)"
	@echo "make pdf-estado-del-arte | pdf-avance | pdf-implementacion | pdf-final"
	@echo "                    Compila una entrega por separado"
	@echo "make clean-tex      Elimina auxiliares de LaTeX (conserva los PDF)"
	@echo "make distclean-tex  clean-tex + elimina los PDF"
	@echo "make help           Muestra esta ayuda"

-include $(DEPS)
