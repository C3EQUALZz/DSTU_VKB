#!/usr/bin/env python3
from pathlib import Path
import sys
import pandas as pd
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
from events import LOG, packets, failures, alarms


def main():
    source = Path(sys.argv[1]) if len(sys.argv) > 1 else LOG
    if not source.is_file():
        sys.exit('No log: ' + str(source))
    events = list(failures(packets(source)))
    if not events:
        print('Нет событий brute-force.')
        sys.exit(2)
    df = pd.DataFrame(events)
    df.source_ip = df.source_ip.replace('', 'unknown')
    keys = ['date', 'source_ip', 'event_type']
    pivot = df.groupby(keys).size().reset_index(name='count')
    incidents = list(alarms(events))
    out = Path.home()
    df.to_csv(out / 'details.csv', index=False)
    pivot.to_csv(out / 'brute_force_events.csv', index=False)
    cols = ['source_ip', 'start', 'end', 'count', 'sample']
    pd.DataFrame(incidents, columns=cols).to_csv(
        out / 'incidents.csv', index=False)
    hours = df.groupby([df.datetime.dt.floor('h'), 'sample']).size()
    counts = hours.unstack(fill_value=0)
    counts.index = counts.index.strftime('%d.%m.%Y %H:%M')
    counts.rename(columns={True: 'Тест', False: 'Журнал ОС'}, inplace=True)
    with PdfPages(out / 'brute_force_report.pdf') as pdf:
        fig, ax = plt.subplots(figsize=(10, 5))
        counts.plot.bar(ax=ax, rot=0, width=.42, color=['#13536a', '#dc862b'])
        ax.set(title='Сообщения об отказах по часам',
               xlabel='Начало часа, UTC', ylabel='Число сообщений')
        ax.legend()
        fig.tight_layout()
        pdf.savefig(fig)
        plt.close(fig)
        fig, ax = plt.subplots(figsize=(10, 5))
        ax.axis('off')
        ax.set_title(f'Сводка отказов   /   записей {len(df)}'
                     f'   /   срабатываний {len(incidents)}')
        top = pivot.nlargest(50, 'count')
        table = ax.table(cellText=top.values, colLabels=keys+['count'],
                         cellLoc='center', loc='center',
                         colColours=['#c8e3e7'] * 4)
        table.scale(1, 1.7)
        ax.text(.5, .08, f'Учебных записей {df["sample"].sum()}. '
                'Порог срабатывания — 5 сообщений за 60 с.',
                ha='center', transform=ax.transAxes)
        pdf.savefig(fig)
        plt.close(fig)
    print(pivot.to_string(index=False))
    print('Events:', len(df), 'Alerts:', len(incidents))
    print('CSV saved:', out / 'brute_force_events.csv')
    print('PDF saved:', out / 'brute_force_report.pdf')


if __name__ == '__main__':
    main()
