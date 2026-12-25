pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // Evalúa una expresión aritmética segura sin usar eval() ni Function().
    // Soporta +, -, *, /, %, ^, paréntesis y decimales con punto o coma.
    // Devuelve null si no es una expresión válida o no contiene operadores.
    function evaluate(rawInput) {
        if (rawInput === undefined || rawInput === null)
            return null;

        const original = String(rawInput).trim();
        if (original.length < 2)
            return null;

        // Solo caracteres aritméticos permitidos (incluye signos tipográficos comunes)
        if (!/^[0-9+\-*/%^().,\s\u00d7\u00f7\u2212]+$/.test(original))
            return null;

        // Normalizar signos tipográficos y coma decimal
        const normalized = original
            .replace(/\u00d7/g, "*")
            .replace(/\u00f7/g, "/")
            .replace(/\u2212/g, "-")
            .replace(/,/g, ".");

        // Debe contener al menos un operador
        if (!/[+\-*/%^]/.test(normalized))
            return null;

        const tokens = root._tokenize(normalized);
        if (!tokens || tokens.length === 0)
            return null;

        // Confirmar que exista al menos un token operador real
        let hasOp = false;
        let hasNum = false;
        for (let i = 0; i < tokens.length; i++) {
            if (tokens[i].type === "op")
                hasOp = true;
            else if (tokens[i].type === "num")
                hasNum = true;
        }
        if (!hasOp || !hasNum)
            return null;

        // Parser recursivo descendente con precedencia estándar
        const state = { tokens: tokens, pos: 0 };
        const value = root._parseExpression(state);
        if (value === null || state.pos !== tokens.length || !isFinite(value))
            return null;

        // Limpiar imprecisiones de coma flotante (ej. 0.1 + 0.2 -> 0.3)
        let cleaned = Math.abs(value) < 1e-12 ? 0 : Number(value.toPrecision(12));
        if (!isFinite(cleaned))
            return null;

        const copyValue = root._formatCopyValue(cleaned);
        const formatted = root._formatDisplayValue(cleaned);
        return {
            expression: original,
            rawValue: cleaned,
            formatted: formatted,
            copyValue: copyValue
        };
    }

    function _tokenize(expr) {
        const tokens = [];
        let i = 0;
        const len = expr.length;

        while (i < len) {
            const ch = expr.charAt(i);
            if (ch === " " || ch === "\t" || ch === "\n" || ch === "\r") {
                i += 1;
                continue;
            }
            if ((ch >= "0" && ch <= "9") || ch === ".") {
                let start = i;
                let dotCount = 0;
                while (i < len) {
                    const c = expr.charAt(i);
                    if (c >= "0" && c <= "9") {
                        i += 1;
                    } else if (c === ".") {
                        dotCount += 1;
                        if (dotCount > 1)
                            return null;
                        i += 1;
                    } else {
                        break;
                    }
                }
                const numStr = expr.slice(start, i);
                if (numStr === ".")
                    return null;
                const num = Number(numStr);
                if (!isFinite(num))
                    return null;
                tokens.push({ type: "num", value: num });
                continue;
            }
            if (ch === "+" || ch === "-" || ch === "*" || ch === "/" || ch === "%" || ch === "^") {
                tokens.push({ type: "op", value: ch });
                i += 1;
                continue;
            }
            if (ch === "(" || ch === ")") {
                tokens.push({ type: "paren", value: ch });
                i += 1;
                continue;
            }
            return null;
        }
        return tokens;
    }

    function _peek(state) {
        return state.pos < state.tokens.length ? state.tokens[state.pos] : null;
    }

    function _consume(state) {
        const tok = state.tokens[state.pos];
        state.pos += 1;
        return tok;
    }

    function _parseExpression(state) {
        let left = root._parseTerm(state);
        if (left === null)
            return null;

        while (true) {
            const tok = root._peek(state);
            if (tok && tok.type === "op" && (tok.value === "+" || tok.value === "-")) {
                root._consume(state);
                const right = root._parseTerm(state);
                if (right === null)
                    return null;
                left = tok.value === "+" ? (left + right) : (left - right);
            } else {
                break;
            }
        }
        return left;
    }

    function _parseTerm(state) {
        let left = root._parseUnary(state);
        if (left === null)
            return null;

        while (true) {
            const tok = root._peek(state);
            if (tok && tok.type === "op" && (tok.value === "*" || tok.value === "/" || tok.value === "%")) {
                root._consume(state);
                const right = root._parseUnary(state);
                if (right === null)
                    return null;
                if (tok.value === "*") {
                    left = left * right;
                } else if (tok.value === "/") {
                    if (right === 0)
                        return null;
                    left = left / right;
                } else {
                    if (right === 0)
                        return null;
                    left = left % right;
                }
            } else {
                break;
            }
        }
        return left;
    }

    function _parseUnary(state) {
        const tok = root._peek(state);
        if (tok && tok.type === "op" && (tok.value === "+" || tok.value === "-")) {
            root._consume(state);
            const operand = root._parseUnary(state);
            if (operand === null)
                return null;
            return tok.value === "-" ? -operand : operand;
        }
        return root._parsePower(state);
    }

    function _parsePower(state) {
        const base = root._parsePrimary(state);
        if (base === null)
            return null;

        const tok = root._peek(state);
        if (tok && tok.type === "op" && tok.value === "^") {
            root._consume(state);
            const exponent = root._parseUnary(state);
            if (exponent === null)
                return null;
            const res = Math.pow(base, exponent);
            return isFinite(res) ? res : null;
        }
        return base;
    }

    function _parsePrimary(state) {
        const tok = root._peek(state);
        if (!tok)
            return null;
        if (tok.type === "num") {
            root._consume(state);
            return tok.value;
        }
        if (tok.type === "paren" && tok.value === "(") {
            root._consume(state);
            const val = root._parseExpression(state);
            if (val === null)
                return null;
            const closing = root._peek(state);
            if (!closing || closing.type !== "paren" || closing.value !== ")")
                return null;
            root._consume(state);
            return val;
        }
        return null;
    }

    function _formatCopyValue(val) {
        if (Math.abs(val) >= 1e12 || (val !== 0 && Math.abs(val) < 1e-8))
            return String(val);
        const s = String(val);
        return s.indexOf(".") !== -1 ? s.replace(/\.?0+$/, "") : s;
    }

    function _formatDisplayValue(val) {
        if (Math.abs(val) >= 1e12 || (val !== 0 && Math.abs(val) < 1e-8))
            return String(val);

        const negative = val < 0;
        const absStr = root._formatCopyValue(Math.abs(val));
        const parts = absStr.split(".");
        const intPart = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, ".");
        const decPart = parts.length > 1 ? parts[1] : "";
        const joined = decPart.length > 0 ? (intPart + "," + decPart) : intPart;
        return negative ? ("-" + joined) : joined;
    }
}
