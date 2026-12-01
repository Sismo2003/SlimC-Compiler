%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int yylineno;
extern FILE *yyin;
int yylex(void);
void yyerror(const char *s);

/* ---------- Tabla de simbolos ---------- */

#define MAX_SIMBOLOS 200
#define MAX_PARAMS   10
#define MAX_ANIDADAS 20

#define T_INT    0
#define T_DOUBLE 1
#define T_CADENA 2

#define C_VARIABLE 0
#define C_FUNCION  1
#define C_MACRO    2

typedef struct {
    char *nombre;
    int clase;                  /* variable, funcion o macro */
    int tipo;                   /* int o double */
    int aridad;                 /* solo funciones */
    int params[MAX_PARAMS];     /* tipos de los parametros */
    char *ambito;               /* "global" o nombre de la funcion */
    int constante;              /* 1 si es const o #define */
} Simbolo;

Simbolo tabla[MAX_SIMBOLOS];
int nsimbolos = 0;
char *ambito_actual = "global";
int funcion_actual = -1;
int errores_semanticos = 0;

const char *nombre_tipo(int t) {
    if (t == T_INT) return "int";
    if (t == T_DOUBLE) return "double";
    return "cadena";
}

void error_semantico(const char *msg) {
    printf("Error semantico en linea %d: %s\n", yylineno, msg);
    errores_semanticos++;
}

/* Busca un simbolo en el ambito actual y despues en el global */
int buscar(const char *nombre) {
    for (int i = 0; i < nsimbolos; i++)
        if (strcmp(tabla[i].nombre, nombre) == 0 && strcmp(tabla[i].ambito, ambito_actual) == 0)
            return i;
    for (int i = 0; i < nsimbolos; i++)
        if (strcmp(tabla[i].nombre, nombre) == 0 && strcmp(tabla[i].ambito, "global") == 0)
            return i;
    return -1;
}

int agregar(char *nombre, int clase, int tipo, int constante) {
    for (int i = 0; i < nsimbolos; i++) {
        if (strcmp(tabla[i].nombre, nombre) == 0 && strcmp(tabla[i].ambito, ambito_actual) == 0) {
            char msg[128];
            sprintf(msg, "'%s' ya fue declarado en este ambito.", nombre);
            error_semantico(msg);
            return i;
        }
    }
    Simbolo *s = &tabla[nsimbolos];
    s->nombre = nombre;
    s->clase = clase;
    s->tipo = tipo;
    s->aridad = 0;
    s->ambito = ambito_actual;
    s->constante = constante;
    return nsimbolos++;
}

int tipo_de_id(char *nombre) {
    int i = buscar(nombre);
    if (i == -1 || tabla[i].clase == C_FUNCION) {
        char msg[128];
        sprintf(msg, "variable '%s' no declarada en el ambito actual.", nombre);
        error_semantico(msg);
        return T_INT;
    }
    return tabla[i].tipo;
}

/* double no se puede guardar en int */
int compatibles(int esperado, int recibido) {
    if (esperado == recibido) return 1;
    if (esperado == T_DOUBLE && recibido == T_INT) return 1;
    return 0;
}

void verificar_asignacion(char *nombre, int tipo_var, int tipo_expr) {
    if (!compatibles(tipo_var, tipo_expr)) {
        char msg[128];
        sprintf(msg, "tipo incompatible en asignacion a '%s' (se esperaba '%s', se recibio '%s').",
                nombre, nombre_tipo(tipo_var), nombre_tipo(tipo_expr));
        error_semantico(msg);
    }
}

/* Argumentos de llamadas (pila para llamadas anidadas) */
int args_tipos[MAX_ANIDADAS][MAX_PARAMS];
int args_n[MAX_ANIDADAS];
int nivel = -1;

int verificar_llamada(char *nombre) {
    int n = args_n[nivel];
    int *tipos = args_tipos[nivel];
    nivel--;

    if (strcmp(nombre, "printf") == 0) return T_INT;   /* funcion de libreria */

    int i = buscar(nombre);
    if (i == -1 || tabla[i].clase != C_FUNCION) {
        char msg[128];
        sprintf(msg, "funcion '%s' no declarada.", nombre);
        error_semantico(msg);
        return T_INT;
    }
    Simbolo *f = &tabla[i];
    if (f->aridad != n) {
        char msg[128];
        sprintf(msg, "la funcion '%s' espera %d argumento(s), pero recibio %d.", nombre, f->aridad, n);
        error_semantico(msg);
        return f->tipo;
    }
    for (int k = 0; k < n; k++) {
        if (!compatibles(f->params[k], tipos[k])) {
            char msg[160];
            sprintf(msg, "tipo incompatible en argumento %d de '%s' (se esperaba '%s', se recibio '%s').",
                    k + 1, nombre, nombre_tipo(f->params[k]), nombre_tipo(tipos[k]));
            error_semantico(msg);
        }
    }
    return f->tipo;
}

int tipo_resultado(int a, int b) {
    return (a == T_DOUBLE || b == T_DOUBLE) ? T_DOUBLE : T_INT;
}
%}

%union {
    char *str;
    int tipo;
}

%token INCLUDE DEFINE INT DOUBLE CONST MAIN RETURN
%token NUM_ENTERO NUM_REAL CADENA
%token <str> ID LIBRERIA

%type <tipo> tipo expresion llamada

%left '+' '-'
%left '*' '/'

%%

programa:
      elementos
    ;

elementos:
      elemento
    | elementos elemento
    ;

elemento:
      INCLUDE LIBRERIA
    | DEFINE ID NUM_ENTERO              { agregar($2, C_MACRO, T_INT, 1); }
    | DEFINE ID NUM_REAL                { agregar($2, C_MACRO, T_DOUBLE, 1); }
    | CONST tipo ID '=' expresion ';'   { agregar($3, C_VARIABLE, $2, 1); verificar_asignacion($3, $2, $5); }
    | funcion
    | funcion_main
    ;

tipo:
      INT       { $$ = T_INT; }
    | DOUBLE    { $$ = T_DOUBLE; }
    ;

funcion:
      tipo ID '('
        {
            funcion_actual = agregar($2, C_FUNCION, $1, 0);
            ambito_actual = $2;
        }
      parametros ')' '{' sentencias '}'
        { ambito_actual = "global"; funcion_actual = -1; }
    ;

funcion_main:
      INT MAIN '(' ')'
        {
            agregar("main", C_FUNCION, T_INT, 0);
            ambito_actual = "main";
        }
      '{' sentencias '}'
        { ambito_actual = "global"; }
    ;

parametros:
      /* vacio */
    | lista_parametros
    ;

lista_parametros:
      parametro
    | lista_parametros ',' parametro
    ;

parametro:
      tipo ID
        {
            agregar($2, C_VARIABLE, $1, 0);
            Simbolo *f = &tabla[funcion_actual];
            f->params[f->aridad++] = $1;
        }
    ;

sentencias:
      /* vacio */
    | sentencias sentencia
    ;

sentencia:
      tipo ID ';'                   { agregar($2, C_VARIABLE, $1, 0); }
    | tipo ID '=' expresion ';'     { agregar($2, C_VARIABLE, $1, 0); verificar_asignacion($2, $1, $4); }
    | ID '=' expresion ';'          { verificar_asignacion($1, tipo_de_id($1), $3); }
    | llamada ';'
    | RETURN expresion ';'
    ;

llamada:
      ID '('
        { nivel++; args_n[nivel] = 0; }
      argumentos ')'
        { $$ = verificar_llamada($1); }
    ;

argumentos:
      /* vacio */
    | lista_argumentos
    ;

lista_argumentos:
      expresion                         { args_tipos[nivel][args_n[nivel]++] = $1; }
    | lista_argumentos ',' expresion    { args_tipos[nivel][args_n[nivel]++] = $3; }
    ;

expresion:
      expresion '+' expresion   { $$ = tipo_resultado($1, $3); }
    | expresion '-' expresion   { $$ = tipo_resultado($1, $3); }
    | expresion '*' expresion   { $$ = tipo_resultado($1, $3); }
    | expresion '/' expresion   { $$ = tipo_resultado($1, $3); }
    | '(' expresion ')'         { $$ = $2; }
    | llamada                   { $$ = $1; }
    | ID                        { $$ = tipo_de_id($1); }
    | NUM_ENTERO                { $$ = T_INT; }
    | NUM_REAL                  { $$ = T_DOUBLE; }
    | CADENA                    { $$ = T_CADENA; }
    ;

%%

void yyerror(const char *s) {
    printf("Error sintactico en linea %d: %s\n", yylineno, s);
}

int main(int argc, char *argv[]) {
    if (argc != 2) {
        printf("Uso: %s archivo.c\n", argv[0]);
        return 1;
    }
    yyin = fopen(argv[1], "r");
    if (!yyin) {
        printf("No se pudo abrir '%s'\n", argv[1]);
        return 1;
    }

    int resultado = yyparse();
    fclose(yyin);

    if (resultado == 0 && errores_semanticos == 0)
        printf("ACCEPT\n");
    else
        printf("Errores semanticos: %d\n", errores_semanticos);
    return 0;
}
