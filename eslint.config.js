import firebaseRulesPlugin from '@firebase/eslint-plugin-security-rules';

export default [
  {
    ignores: ['dist/**/*', 'node_modules/**/*', 'godot_project/**/*', 'godot_project_backup/**/*'],
  },
  firebaseRulesPlugin.configs['flat/recommended'],
];
